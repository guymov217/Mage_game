extends Node
## How busy each trial creature is against a wizard who only stands there, and what its fall looks like.
## Run: --headless --single-threaded-scene --path . --fixed-fps 120 -- --probe creature_pulse   (SET=0/2 takes every second one,
## ONLY=glyph_moth,mana_leech just those). In the story's own room and lesson; ROOM=trial measures the bare trial.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const WATCH_S := 16.0


func _ready() -> void:
	var part := OS.get_environment("SET")
	var from := int(part.get_slice("/", 0)) if part != "" else 0
	var step := int(part.get_slice("/", 1)) if part != "" else 1
	for i in range(from, CreatureDirector.encounters().size(), step):
		var only := OS.get_environment("ONLY")
		if only == "" or String(CreatureDirector.encounters()[i].id) in only.split(","):
			await _watch(i)
	get_tree().quit()


func _watch(i: int) -> void:
	var key: String = CreatureDirector.encounters()[i].id
	var d := CreatureDirector.open(self, i, true, false, {} if OS.get_environment("ROOM") == "trial" else AcademySession.saved_look())
	# AcademyCourse tells the creature which page of the story it is on, and some hunt another way there.
	if OS.get_environment("ROOM") != "trial":
		for beat in Course.ROOMS.size():
			if Course.TASKS[beat] == "" and Course.route()[Course.ROOMS[beat]] == key:
				d.set_meta("story_beat", beat)
				d.set_meta("course_step", beat + 1)
				break
	for k in 10:
		await get_tree().physics_frame
	if d.active.is_empty():
		print("PULSE %s none" % key)
		d.yard.queue_free()
		await get_tree().process_frame
		return
	var a: Creature = d.active[0]
	var last := a.pos()
	var path := 0.0
	var still := 0.0
	var gap := 0.0
	var worst := 0.0
	var attacks := 0
	var first := -1.0
	var was := false
	var t := 0.0
	var dt := 1.0 / 120.0
	while t < WATCH_S and not d.finished and is_instance_valid(a) and a.alive:
		await get_tree().physics_frame
		t += dt
		var v := a.pos().distance_to(last)
		last = a.pos()
		path += v
		var busy: bool = a.telegraph > 0.0 or (a.moves != null and a.moves.busy()) or String(a.memory.get("move", "")) != "" \
			or String(a.memory.get("phase_move", "")) != "" or String(a.memory.get("storm_move", "")) != ""
		if busy and not was:
			attacks += 1
			if first < 0.0:
				first = t
		was = busy
		if busy or v / dt > 0.2:
			gap = 0.0
		else:
			still += dt
			gap += dt
			worst = maxf(worst, gap)
	var line := "PULSE %-20s boss=%s n=%d t=%4.1f lost=%s path/s=%.2f still=%2d%% longest_still=%.1f moves/10s=%.1f first=%.1f" % [
		key, a.cfg.boss, d.active.size(), t, d.finished, path / t, roundi(100.0 * still / t), worst, 10.0 * attacks / t, first]
	# The fall: how far down and over it goes, and when it lies still.
	if not d.finished and a.alive:
		var h0 := a.pos().y
		var up0 := a.torso.global_basis.y
		var cells0: int = a.visual.cell_count()
		d.defeat(a)
		var rest := -1.0
		var at := {}
		for k in 360:
			await get_tree().physics_frame
			if not is_instance_valid(a) or not is_instance_valid(a.torso):
				break
			if k in [60, 180, 359]:
				at[k] = "%.1fs:drop=%.2f tilt=%d cells=%d%% shown=%s" % [(k + 1) * dt, h0 - a.torso.global_position.y,
					roundi(rad_to_deg(up0.angle_to(a.torso.global_basis.y))), roundi(100.0 * a.visual.cell_count() / maxf(1.0, cells0)), a.visual.visible]
			if rest < 0.0 and k > 20 and a.torso.linear_velocity.length() < 0.05:
				rest = (k + 1) * dt
		line += " | height=%.2f rest=%.1f %s" % [a.extent.y if is_instance_valid(a) else 0.0, rest, " ".join(at.values())]
	print(line)
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
