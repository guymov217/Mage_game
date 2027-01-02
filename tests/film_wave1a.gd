extends "res://tests/pair_wave_kit.gd"
## Films and stills of the eight pairs of wave 1, team a (main.gd -- --probe film_wave1a; not in the gate). A real offline duel
## with the wide book, the spell drawn, paid and fired, the rival on his feet and moving; only the places and the camera are staged.
##   PAIRS=rainbow,amber_print   which takes (all of them by default)     FORM=wall   another form than the take's own
##   TAKE={"room": [...]}        other values for that take, as GDScript writes them
##   STILLS=<folder> AT=0.4,1.2  only these moments (seconds after the release), as PNG; without it a film, cut by the printed frames
const Furniture := preload("res://scripts/ordan/maps/party_furniture.gd")
## where: the lane's middle; gap; aim (foe | ahead metres); eye and mark from the lane's middle (x along the lane, z beside it)
## x, z: that middle in the hall; fz: the rival starts beside the lane and steps into it
const TAKES := {
	"even_step": {"form": "bolt", "gap": 4.6, "x": 3.8, "eye": Vector3(1.7, 1.8, 3.7), "mark": Vector3(4.0, 0.95, -0.5), "fov": 54.0, "secs": 3.8, "foe": "still",
		"eye2": Vector3(2.9, 1.75, 3.4), "move": [0.4, 1.0], "follow": 0.5, "room": [["tea", 2.9, -0.92, 1.57], ["catch", 2.9, -1.77, 1.57]]},
	"tumble": {"form": "bolt", "gap": 5.0, "x": 0.9, "z": 2.6, "eye": Vector3(5.6, 1.6, -4.0), "mark": Vector3(4.6, 1.2, 0.4), "fov": 58.0, "secs": 3.6, "foe": "still",
		"eye2": Vector3(6.6, 1.25, -0.9), "move": [0.5, 1.5], "follow": 0.8, "room": [["tea", 4.4, 0.0, 1.57]]},
	"springboard": {"form": "bolt", "gap": 4.6, "x": 4.8, "eye": Vector3(2.6, 1.3, 5.0), "mark": Vector3(1.7, 1.7, 0.0), "fov": 60.0, "secs": 4.8, "foe": "still"},
	"carousel": {"form": "bolt", "gap": 5.0, "x": 4.4, "eye": Vector3(2.5, 1.9, -3.9), "mark": Vector3(1.55, 1.3, 0.0), "fov": 66.0, "secs": 4.2, "foe": "still",
		"room": [["tea", -0.2, 1.9, 0.4], ["catch", 2.1, 1.7, 0.0], ["study", 4.0, 3.5, 3.66]]},
	"momentum_mine": {"form": "wall", "gap": 8.8, "x": -5.4, "z": -2.5, "cz": -1.2, "eye": Vector3(-1.8, 1.6, 4.1), "mark": Vector3(-1.8, 1.05, 0.0), "fov": 62.0, "secs": 5.0, "foe": "charge", "to": -6.0, "at": Vector3(-1.0, 0.02, -1.2),
		"room": [["study", -3.5, 0.1, 1.57]]},
	"repelling_palm": {"form": "nova", "gap": 4.4, "x": 7.2, "eye": Vector3(0.2, 2.2, 5.3), "mark": Vector3(-0.5, 0.95, 0.0), "fov": 66.0, "secs": 4.2, "foe": "still",
		"room": [["tea", -0.6, 0.0, 1.57], ["still", -2.3, -1.9, 0.3], ["catch", -3.9, 0.5, 1.2]]},
	"wall_wrestler": {"form": "bolt", "gap": 5.0, "x": 4.4, "eye": Vector3(3.2, 1.9, 5.2), "mark": Vector3(4.4, 1.1, 0.0), "fov": 54.0, "secs": 4.2, "foe": "still",
		"eye2": Vector3(3.5, 2.3, 1.7), "move": [0.55, 1.15], "follow": 0.6, "room": [["study", 5.5, 0.0, -1.57]]},
	"weathering": {"form": "bolt", "gap": 5.0, "x": 5.0, "eye": Vector3(2.6, 1.7, 4.4), "mark": Vector3(1.7, 0.85, 0.0), "fov": 50.0, "secs": 4.3, "foe": "still",
		"room": [["tea", 0.95, 0.0, 1.57]]},
}
var m: DuelMatch
var lens: Camera3D
var id := ""
var take := {}
var since := -1.0
var cast_: Node
var way := 1.0
var stills := OS.get_environment("STILLS")
var _due: Array = []
var _shooting := false
var _done := {}
var look_ := Vector3.INF


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 1.0
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	print("FILM ", "ok " if ok else "BAD ", what)
	return ok


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


## The kit draws a sample a frame; a film renders 24 a second, so this pen keeps the physics clock.
func draw(court: Courtyard, st: Stroke, h := R) -> void:
	var ci := court.caster
	ci.press(h)
	var end_t := maxf(st.released_at, st.times[st.size() - 1])
	var i := 1
	var fr := 0
	while fr / 120.0 < end_t or i < st.size():
		fr += 1
		while i < st.size() and st.times[i] <= fr / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(h)
	await get_tree().physics_frame


## SCOUT=library,bell_market prints each arena's free floor (a dot is half a metre of open ground up to 2.3 m; x to the right, z down).
func _scout(names: PackedStringArray) -> void:
	for n in names:
		m = await plain({"book": wide(), "arena": n, "headless": true, "round_s": 90.0, "final_test_at_s": 89.0, "first_matches": false})
		for i in 2:
			m.wizard(i).f.teleport(Vector3(i, 0, 40), true)
		await Kit.steps(self, 12)
		var space: PhysicsDirectSpaceState3D = m.court.get_world_3d().direct_space_state
		var q := PhysicsShapeQueryParameters3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.5, 1.9, 0.5)
		q.shape = box
		q.collision_mask = VoxelPart.LAYER_WORLD
		print("SCOUT ", n)
		for z in range(-26, 27):
			var line := ""
			for x in range(-36, 37):
				q.transform.origin = Vector3(x * 0.5, 1.35, z * 0.5)
				line += "#" if not space.intersect_shape(q, 1).is_empty() else ("." if not space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x * 0.5, 0.4, z * 0.5), Vector3(x * 0.5, -0.4, z * 0.5), VoxelPart.LAYER_WORLD)).is_empty() else " ")
			print("%5.1f |%s|" % [z * 0.5, line])
		await Kit.close(self, m)
	get_tree().quit()


func _run() -> void:
	if OS.get_environment("SCOUT") != "":
		await _scout(OS.get_environment("SCOUT").split(","))
		return
	var names := OS.get_environment("PAIRS").split(",", false) if OS.get_environment("PAIRS") != "" else PackedStringArray(TAKES.keys())
	for n in names:
		id = n
		take = (TAKES[n] as Dictionary).duplicate()
		if OS.get_environment("FORM") != "":
			take.form = OS.get_environment("FORM")
		if OS.get_environment("TAKE") != "":
			take.merge(str_to_var(OS.get_environment("TAKE")), true)
		if OS.get_environment("ARENA") != "":
			take.arena = OS.get_environment("ARENA")
		for k in ["x","z"]:
			if OS.get_environment(k.to_upper()) != "":
				take[k] = float(OS.get_environment(k.to_upper()))
		if OS.get_environment("SECS") != "":
			take.secs = float(OS.get_environment("SECS"))
		await _take()
	get_tree().quit()


func _at(x: float, z := 0.0) -> Vector3:
	return Vector3(x + float(take.get("x", 0.0)), 0.0, z + float(take.get("z", 0.0)))


func _take() -> void:
	since = -1.0
	look_ = Vector3.INF
	_done = {}
	_told = {}
	_heard = {}
	_due = Array(OS.get_environment("AT").split_floats(",", false)) if OS.get_environment("AT") != "" else [0.4, 1.2, 2.4]
	m = await plain({"book": wide(), "arena": take.get("arena", "library"), "headless": false, "round_s": 90.0, "final_test_at_s": 89.0, "first_matches": false})
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	var gap := float(take.gap)
	for i in 2:
		m.wizard(i).f.teleport(_at((i - 0.5) * gap, float(take.get("fz", 0.0)) if i == 1 else float(take.get("cz", 0.0))), true)
	await Kit.steps(self, 40)
	lens = Camera3D.new()
	lens.near = 0.05
	lens.fov = take.fov
	lens.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	m.court.add_child(lens)
	lens.global_position = _at(take.eye.x, take.eye.z) + UP * take.eye.y
	lens.look_at(_at(take.mark.x, take.mark.z) + UP * take.mark.y)
	await _stage()
	var f := m.wizard(1).f
	cast_ = null
	var goal: Vector3 = f.torso.global_position
	if take.get("ahead", 0.0) > 0.0 or take.form in ["wall", "raise", "rune"]:
		goal = m.wizard(0).f.torso.global_position.slide(UP) + Vector3.RIGHT * float(take.get("ahead", gap - 1.0))
	goal = _goal(goal)
	print("FILM take ", id, " ", take.form)
	cast_ = await cast_pair(m, BOOK[id], take.form, goal)
	check(cast_ != null, "cast " + id)
	since = 0.0
	if stills == "" and OS.get_environment("DRY") == "":
		get_viewport().disable_3d = false
		print("FILM FROM %s %d" % [id, Engine.get_frames_drawn()])
	if take.has("then"):
		# A second, ordinary spell of the same wizard: what throws the man through the ring.
		await Kit.steps(self, 10)
		var then: Array = take.then
		await cast_pair(m, then, "bolt", m.wizard(1).f.torso.global_position)
	while since < float(take.secs) and (stills == "" or not _due.is_empty() or _shooting):
		await get_tree().physics_frame
	if take.form == "beam":
		m.court.caster.unpress(m.court.caster.wand_hand())
	print("FILM TO %s %d  told %s" % [id, Engine.get_frames_drawn(), _said()])
	get_viewport().disable_3d = true
	lens.queue_free()
	since = -1.0
	await Kit.close(self, m)
	m = null


var _told := {}
var _heard := {}


func _new_words() -> String:
	var out := []
	for k: String in _told:
		if not _heard.has(k):
			_heard[k] = true
			out.append("%s=%s" % [k, str(_told[k]).left(40)])
	return " ".join(out)


func _said() -> String:
	return str(_told.keys())


func _process(_dt: float) -> void:
	if since < 0.0 or lens == null or not is_instance_valid(lens):
		return
	lens.current = true
	_hold_camera(_dt)
	if stills != "" and not _shooting and not _due.is_empty() and since >= float(_due[0]):
		_shooting = true
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		var eyes := OS.get_environment("EYES").split(";", false)      # (x,y,z, look x,y,z from the lane's middle; several views of one moment)
		get_tree().paused = not eyes.is_empty()
		for e in maxi(1, eyes.size()):
			if not eyes.is_empty():
				var n := (eyes[e] as String).split_floats(",")
				lens.global_position = _at(n[0], n[2]) + UP * n[1]
				lens.look_at(_at(n[3], n[5]) + UP * n[4])
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s_%03d%s.png" % [stills, id, take.form, roundi(at * 100.0), "_%d" % e if not eyes.is_empty() else ""])
		get_tree().paused = false
		get_viewport().disable_3d = true
		_shooting = false


func _physics_process(dt: float) -> void:
	if get_tree().paused or m == null or not is_instance_valid(m) or m.phase != "fight" or m.court.wizards.size() < 2 or lens == null:
		return
	if since >= 0.0:
		since += dt
		if is_instance_valid(cast_):
			_told.merge(cast_.told, true)
		if OS.get_environment("DRY") != "" and fmod(since, 0.1) < dt:
			var o := m.wizard(1).f
			var p := o.torso.global_position - _at(0)
			var e := m.wizard(0).f.torso.global_position - _at(0)
			print("  %.1f foe (%.2f %.2f %.2f) %s J%.0f  me (%.2f %.2f) %s %s" % [since, p.x, p.y, p.z, o.state, o.blood if "blood" in o else 0.0, e.x, e.y, m.wizard(0).f.state, _new_words()])
	var foe := m.wizard(1)
	if not is_instance_valid(foe) or not foe.f.alive:
		return
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	if take.foe == "pace":
		var z := foe.f.torso.global_position.z - float(take.get("z", 0.0))
		if absf(z) > 0.9:
			way = signf(z)
		m.inputs[1].move_axis = Vector2(way * 0.7, 0.0)
	elif take.foe == "charge":
		aim_at(m, _at(float(take.to)) + UP * 1.1, 1)
		# (at a run, as everybody goes forward in a friends' battle; a two-seat duel only knows the walk)
		var goes: bool = since > 0.5 and foe.f.state == "stand" and not _told.has("boosted")
		m.inputs[1].move_axis = Vector2(0.0, 1.0) if goes else Vector2.ZERO
		foe.sprint = goes
	elif take.foe == "step" and since > 0.1 and absf(foe.f.torso.global_position.z - _at(0).z) > 0.2:
		m.inputs[1].move_axis = Vector2(signf(foe.f.torso.global_position.z - _at(0).z), 0.0)
	else:
		m.inputs[1].move_axis = Vector2.ZERO
	_act(maxf(since, 0.0) if since >= 0.0 else -1.0)


## eye2, move: the camera walks there between these two seconds; follow: how much of the look stays on the rival.
func _hold_camera(dt: float) -> void:
	if get_tree().paused or (not take.has("eye2") and not take.has("follow")):
		return
	var u := 0.0
	if take.has("eye2"):
		u = smoothstep(float(take.move[0]), float(take.move[1]), maxf(0.0, since))
	var eye: Vector3 = (take.eye as Vector3).lerp(take.get("eye2", take.eye), u)
	lens.global_position = _at(eye.x, eye.z) + UP * eye.y
	var goal := _at(take.mark.x, take.mark.z) + UP * float(take.mark.y)
	var f := m.wizard(1).f
	if since > 0.15 and is_instance_valid(f.torso):
		goal = goal.lerp(f.torso.global_position, float(take.get("follow", 0.0)))
	look_ = goal if not look_.is_finite() else look_.lerp(goal, 1.0 - exp(-7.0 * dt))
	lens.look_at(look_)


## True once, when the clock of the take has passed `at`.
func _once(at: float, what: String) -> bool:
	if since < at or _done.has(what):
		return false
	_done[what] = true
	return true


# ------------------------------------------------------------------------------------------------ what each take needs of its own

var room_: Array = []


## The furniture of the social courts, of the game's own making, set beside the man this take is about.
func _stage() -> void:
	room_ = []
	for r: Array in take.get("room", []):
		var b := Furniture.build(m.court, r[0], _at(r[1], r[2]), r[3], true)
		b.set(&"light_layers", 1)
		room_.append(b)
	await Kit.steps(self, 12)


func _goal(at: Vector3) -> Vector3:
	match id:
		"weathering":
			return _at(1.7) + UP * 0.8
		"momentum_mine":
			return _at(take.at.x, take.at.z) + UP * take.at.y
	return at


func _act(_t: float) -> void:
	if since < 0.0:
		return
	match id:
		"weathering":
			# He walks up to his cover and leans on it.
			if since > 1.35 and since < 2.6:
				m.inputs[1].move_axis = Vector2(0.0, 0.8)
		"springboard":
			# And the wizard who laid it takes the second jump himself.
			if since > 1.0 and since < 3.6:
				m.inputs[0].move_axis = Vector2(0.0, 1.0)
			else:
				m.inputs[0].move_axis = Vector2.ZERO
