extends Node
## Expert boss behaviour is independent of the arena's moving hazards.
## Use the same drawn strokes and aimed steam chain as the normal trials.
const Wand := preload("res://tests/test_trial_bosses.gd")
var t


func _open(key: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of(key), true, false, {}, "expert")
	d.caster.show_placeholder = false
	d.yard.caster.frame_clock = true
	for i in 3:
		await get_tree().physics_frame
	t.check(d.difficulty == "hard" and d.active.size() == 1, "one expert boss")
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _wand(d: CreatureDirector) -> Node:
	var pen := Wand.new()
	pen.t = t
	d.add_child(pen)
	return pen


func test_expert_storm_warns_before_fasting_and_takes_aimed_steam() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	d.guard_button = MOUSE_BUTTON_RIGHT
	var warned := false
	var discharged := false
	var fixed := Vector3.ZERO
	for i in 420:
		await get_tree().physics_frame
		if a.telegraph > 0 and not warned:
			warned = true
			fixed = a.memory.target
			t.check(a.telegraph >= 0.3 and a.memory.marks.size() == 1, "fork marks a full warning")
		for shot: Dictionary in d.projectiles._shots:
			if shot.enemy and shot.school == "lightning" and not discharged:
				t.check(warned and fixed == a.memory.target, "the announced bolt never retargets")
				discharged = true
		if a.memory.hungry:
			break
	t.check(discharged and a.memory.hungry and a.memory.marks.is_empty(), "fasting opens a real window after the shot")
	d.guard_button = 0
	await get_tree().physics_frame
	await _wand(d)._aim_and_cast(d,"steam")
	t.check(d.finished and d.victory, "a drawn Water and Fire bolt still solves the storm")
	await _close(d)


func test_expert_storm_recovers_and_offers_another_window() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	# Isolate the boss's own rhythm even without environmental pressure.
	d.challenge.stop()
	d.guard_button = MOUSE_BUTTON_RIGHT
	var opened := -1.0
	var closed := -1.0
	for i in 1400:
		await get_tree().physics_frame
		if a.memory.hungry and opened < 0.0:
			opened = a.age
		elif not a.memory.hungry and opened >= 0.0 and closed < 0.0:
			closed = a.age
			t.check(a.telegraph >= 0.3, "a missed chance returns to a full tell")
		elif closed >= 0.0 and a.memory.hungry:
			break
	t.check(opened > 0 and closed-opened >= float(a.cfg.interval)-0.01, "a full attack interval for drawing")
	t.check(closed > 0 and a.memory.hungry and a.memory.turn >= 2, "the cloud attacks and cools again")
	await _close(d)


func test_expert_chalk_asks_for_every_school_once() -> void:
	var d := await _open("forgotten_lecturer")
	var a := d.active[0]
	var pen := _wand(d)
	var answers := []
	for i in 4:
		for j in 200:
			if a.telegraph > 0:
				break
			await get_tree().physics_frame
		var school: String = a.memory.lesson
		if not t.check(school in ["fire","earth","ice","water"] and school not in answers, "a distinct readable glyph"):
			break
		answers.append(school)
		t.check(a.telegraph >= 4.9 and a.memory.marks.size() == 1, "time to read and copy")
		await pen._copy(d,d.glyph(school))
		t.eq(a.memory.stage,i+1,"only the displayed glyph earns a mark")
		t.eq(d.victory,i == 3,"all four marks are necessary")
	await _close(d)


func test_expert_chalk_changes_on_retry_and_repeats_a_missed_lesson() -> void:
	var d := await _open("forgotten_lecturer")
	var opener: String = d.active[0].memory.paper[0]
	await _close(d)
	d = await _open("forgotten_lecturer")
	var a := d.active[0]
	var pen := _wand(d)
	await pen._windup(a)
	var expected: String = a.memory.lesson
	t.check(opener != expected, "a retry changes the opening glyph")
	# A short burst cannot physically stagger the lecturer across the room.
	await pen._copy(d,d.glyph(opener),"burst")
	t.eq(a.memory.stage,0,"a memorised opener receives no credit")
	t.check(a.memory.wrong_spell == d.caster.events.back() and a.telegraph >= 0.3, "failed cast returns after warning")
	for i in 420:
		await get_tree().physics_frame
		if a.memory.turn >= 1 and a.telegraph > 0.0:
			break
	t.eq(a.memory.turn,1,"one returned cast")
	t.eq(a.memory.lesson,expected,"the missed glyph remains solvable")
	await _close(d)
