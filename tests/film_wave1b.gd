extends "res://tests/pair_wave_kit.gd"
## Films and stills of the eight pairs of wave 1, team b (main.gd -- --probe film_wave1b; not in the gate). A real offline duel
## with the wide book, the spell drawn, paid and fired, the rival on his feet and moving; only the places and the camera are staged.
##   PAIRS=rainbow,amber_print   which takes (all of them by default)     FORM=wall   another form than the take's own
##   STILLS=<folder> AT=0.4,1.2  only these moments (seconds after the release), as PNG; without it a film, cut by the printed frames
const Fixtures := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
## where: the lane's middle; gap; aim (foe | ahead metres); eye and mark from the lane's middle (x along the lane, z beside it)
const TAKES := {
	"rainbow": {"form": "bolt", "arena": "library", "x": -3.4, "z": -1.6, "gap": 4.2, "eye": Vector3(4.6, 1.9, 7.2), "mark": Vector3(4.6, 1.55, 0.0), "fov": 54.0, "secs": 5.1, "foe": "flee"},
	"amber_print": {"form": "bolt", "arena": "library", "z": -1.6, "gap": 5.0, "eye": Vector3(1.5, 1.45, 4.7), "mark": Vector3(1.9, 1.05, 0.0), "fov": 48.0, "secs": 3.7, "foe": "pace"},
	"dark_adapt": {"form": "bolt", "arena": "library", "z": -1.6, "gap": 5.6, "eye": Vector3(0.6, 1.45, 5.9), "mark": Vector3(1.3, 1.85, 0.0), "fov": 56.0, "secs": 5.0, "foe": "still"},
	"smoke_lid": {"form": "bolt", "arena": "library", "z": -1.6, "gap": 4.4, "eye": Vector3(1.0, 2.0, 5.0), "mark": Vector3(1.3, 1.3, 0.0), "fov": 50.0, "secs": 7.3, "foe": "still"},
	"fool_plate": {"form": "bolt", "arena": "library", "z": -1.6, "gap": 6.0, "eye": Vector3(1.9, 1.6, 5.6), "mark": Vector3(2.3, 0.95, 0.0), "fov": 50.0, "secs": 3.9, "foe": "still"},
	"lens_parade": {"form": "bolt", "arena": "library", "x": -2.5, "z": -1.6, "gap": 6.0, "eye": Vector3(3.0, 1.7, 7.7), "mark": Vector3(3.1, 1.5, 0.0), "fov": 54.0, "secs": 4.1, "foe": "still"},
	"stale_light": {"form": "bolt", "arena": "library", "x": -2.0, "z": -1.6, "gap": 5.0, "eye": Vector3(5.6, 1.5, 4.9), "mark": Vector3(4.3, 1.1, 0.0), "fov": 50.0, "secs": 3.3, "foe": "flee"},
	"sundial": {"form": "bolt", "arena": "library", "x": -1.0, "z": -1.6, "gap": 3.6, "eye": Vector3(1.6, 1.7, 7.4), "mark": Vector3(1.9, 1.7, 0.0), "fov": 50.0, "secs": 5.9, "foe": "still"},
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


func _run() -> void:
	var names := OS.get_environment("PAIRS").split(",", false) if OS.get_environment("PAIRS") != "" else PackedStringArray(TAKES.keys())
	if (OS.get_environment("DRY") != "" or OS.get_environment("ALL") != "") and OS.get_environment("FORM") == "":
		# A dry run goes through every form, the long bolt first.
		var all := PackedStringArray()
		for n in names:
			for form: String in (Array((OS.get_environment("FORMS") if OS.get_environment("FORMS") != "" else "bolt,burst,beam,wall,nova,rune,raise,imbue").split(",")) if n.get_slice_count(":") < 2 else [n.get_slice(":", 1)]):
				all.append(n.get_slice(":", 0) + ":" + form)
		names = all
	for entry in names:
		_alive_ms = Time.get_ticks_msec()
		var n := entry.get_slice(":", 0)
		id = n
		take = (TAKES[n] as Dictionary).duplicate()
		if entry.get_slice_count(":") > 1:
			take.form = entry.get_slice(":", 1)
		if OS.get_environment("FORM") != "":
			take.form = OS.get_environment("FORM")
		if OS.get_environment("ARENA") != "":
			take.arena = OS.get_environment("ARENA")
		if OS.get_environment("SECS") != "":
			take.secs = float(OS.get_environment("SECS")) * (1.0 if take.form == "bolt" or OS.get_environment("DRY") == "" else 0.7)
		await _take()
	get_tree().quit()


func _at(x: float, z := 0.0) -> Vector3:
	return Vector3(x + float(take.get("x", 0.0)), 0.0, z + float(take.z))


func _take() -> void:
	since = -1.0
	_done = {}
	_told = {}
	_heard = {}
	if OS.get_environment("ALL") != "" and take.form != "bolt":
		_due = [0.35, 0.9, 1.7]
	else:
		_due = Array(OS.get_environment("AT").split_floats(",", false)) if OS.get_environment("AT") != "" else [0.4, 1.2, 2.4]
	var o := {"book": wide(), "arena": take.arena, "headless": false, "round_s": 90.0, "final_test_at_s": 89.0, "first_matches": false}
	if int(take.get("seats", 2)) == 4:
		# (A bot room of four on one machine. The wide book is opened in it here, for the picture's sake; the bots only stand.)
		o.merge({"party": true, "foe": "bot", "training": true, "players": 4, "teams": false}, true)
	m = await plain(o)
	if m.casters.size() > 2:
		for b: Node in m.training_bots:
			b.process_mode = Node.PROCESS_MODE_DISABLED
		for cs: Caster in m.casters:
			cs.symbols = wide()
		load("res://scripts/duel/pairs/unique_pairs.gd").attach_books(m.court, m.casters)
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	var gap := float(take.gap)
	for i in 2:
		m.wizard(i).f.teleport(_at((i - 0.5) * gap), true)
	for i in range(2, m.court.wizards.size()):
		m.wizard(i).f.teleport(_at(gap * 0.5 + [-0.95, 0.75][i - 2], [1.25, 1.05][i - 2]), true)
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
	while since < float(take.secs) and (stills == "" or OS.get_environment("ALL") != "" or not _due.is_empty() or _shooting):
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


var _alive_ms := 0


func _process(_dt: float) -> void:
	if _alive_ms > 0 and Time.get_ticks_msec() - _alive_ms > (240000 if stills != "" or OS.get_environment("DRY") != "" else 1500000):
		print("FILM BAD stuck in ", id)
		get_tree().quit(1)
	if since < 0.0 or lens == null or not is_instance_valid(lens):
		return
	lens.current = true
	if stills != "" and not _shooting and not _due.is_empty() and since >= float(_due[0]):
		_shooting = true
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s_%03d.png" % [stills, id, take.form, roundi(at * 100.0)])
		get_viewport().disable_3d = true
		_shooting = false


func _physics_process(dt: float) -> void:
	if m == null or not is_instance_valid(m) or m.phase != "fight" or m.court.wizards.size() < 2 or lens == null:
		return
	if since >= 0.0:
		since += dt
		if is_instance_valid(cast_):
			_told.merge(cast_.told, true)
		if (OS.get_environment("DRY") != "" or OS.get_environment("ALL") != "") and fmod(since, 0.1 if take.form == "bolt" else 0.3) < dt:
			var o := m.wizard(1).f
			var p := o.torso.global_position - _at(0)
			var e := m.wizard(0).f.torso.global_position - _at(0)
			if OS.get_environment("DRY") == "2" and take.form == "bolt" and SolidPieces.current != null:
				for q: SolidPieces.Piece in SolidPieces.current.pieces:
					if q.in_flight():
						print("    fly %s %s %.1f m/s %.1f kg" % [q.school, q.pos - _at(0), q.vel.length(), q.mass_kg])
			if is_instance_valid(cast_) and "balls" in cast_:
				for b: Dictionary in cast_.balls:
					print("    boulder %s r %.2f pace %s" % [(b.at as Vector3) - _at(0), cast_.size_of(b), b.get("waits", "-")])
			print("  grow %.2f hat %s" % [o.draw_grow, "off" if m.wizard(1).hat == null or m.wizard(1).hat.flown else "on"])
			print("  %.1f foe (%.2f %.2f %.2f) %s J%.0f  me (%.2f %.2f) %s %s" % [since, p.x, p.y, p.z, o.state, o.blood if "blood" in o else 0.0, e.x, e.y, m.wizard(0).f.state, _new_words()])
	var foe := m.wizard(1)
	if not is_instance_valid(foe) or not foe.f.alive:
		return
	if take.foe == "flee" and since > 0.12:
		# He has had enough and runs for it.
		aim_at(m, foe.f.torso.global_position + Vector3.RIGHT * 8.0 + UP * 0.2, 1)
	else:
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
	if take.foe == "pace" and since > 0.35:
		var z := foe.f.torso.global_position.z - float(take.z)
		if absf(z) > 0.9:
			way = signf(z)
		m.inputs[1].move_axis = Vector2(way * 0.7, 0.0)
	else:
		m.inputs[1].move_axis = Vector2.ZERO
	_act(maxf(since, 0.0) if since >= 0.0 else -1.0)


## True once, when the clock of the take has passed `at`.
func _once(at: float, what: String) -> bool:
	if since < at or _done.has(what):
		return false
	_done[what] = true
	return true


# ------------------------------------------------------------------------------------------------ what each take needs of its own

## The nave's middle is cleared for the picture: no well, no cases and desks between the lens and the two men.
func _sweep_hall(keep := 0) -> Array:
	var kept := []
	var hall: Node = m.court.get("hall")
	if hall == null:
		return kept
	hall._clear_cistern()
	hall.cistern.visible = false
	for g: MeshInstance3D in (hall.dressing.find_children("*", "MeshInstance3D", true, false) if hall.dressing != null else []):
		if g.mesh is CylinderMesh and g.global_position.slide(UP).length() < 0.4 and g.global_position.y < 1.5:
			g.visible = false
	for b: Node3D in hall.books:
		if absf(b.global_position.z) < 6.2 and not (keep > 0 and b.get_meta("on", "") == "table"):
			b.visible = false
	hall.water.position.y -= 40.0
	for b: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(b) or b.masonry or absf(b.global_position.z) > 6.2 or absf(b.global_position.x) > 9.6 or b.global_position.y > 2.5 or not m.court.is_ancestor_of(b):
			continue
		if kept.size() < keep and b.model == "lib_table":
			kept.append(b)
		else:
			b.global_position.y -= 40.0
	return kept


func _stage() -> void:
	var kept := _sweep_hall(2 if id == "fool_plate" else 1 if id == "smoke_lid" else 0)
	await Kit.steps(self, 2)
	match id:
		"fool_plate":
			# He stands behind a desk of the hall, as a man in trouble does; another stands behind him.
			if kept.size() == 2:
				if OS.get_environment("DRY") != "":
					for b: Breakable in kept:
						b.hit.connect(func(who: Breakable, at: Vector3, J: float, _d: Vector3): print("  HIT %s at %s J %.1f" % [who.name, at - _at(0), J]))
				(kept[0] as Breakable).global_position = _at(1.5)
				(kept[1] as Breakable).global_position = _at(3.9, -1.9)
				m.wizard(1).f.teleport(_at(2.75), true)
				await Kit.steps(self, 30)
		"smoke_lid":
			# (a desk of the hall between the two, in the way of whoever cannot see it)
			if kept.size() == 1:
				(kept[0] as Breakable).global_position = _at(1.2)
				await Kit.steps(self, 30)
		"sundial":
			_lamp()
			await Kit.steps(self, 2)
	await Kit.steps(self, 1)


var lamp_: OmniLight3D


## One lamp of the hall that the take can push: a brazier's light low behind the man.
func _lamp() -> void:
	for l: Light3D in Fixtures.fixtures(m.court):
		l.visible = false
	lamp_ = OmniLight3D.new()
	lamp_.name = "HallLamp"
	lamp_.light_color = Color("ffd9a0")
	lamp_.light_energy = 6.0
	lamp_.omni_range = 11.0
	lamp_.shadow_enabled = true
	m.court.add_child(lamp_)
	# (A lantern round it, so that one sees what throws the shadow.)
	var box := VoxelShape.new()
	var cells := []
	for x in range(-1, 2):
		for y in range(-2, 3):
			for z in range(-1, 2):
				var frame := absi(x) + absi(z) == 2 or absi(y) == 2
				cells.append(VoxelShape.cube(Vector3(x, y, z) * 0.075, 0.076, Color("3a2a1c") if frame else Color("ffd48a"), 0.0 if frame else 2.2))
	box.set_cubes(cells)
	lamp_.add_child(box)
	for g: GeometryInstance3D in box.find_children("*", "GeometryInstance3D", true, false) + ([box] if box is GeometryInstance3D else []):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp_.global_position = m.wizard(1).f.torso.global_position + Vector3(-0.2, 3.0, -0.6)


func _goal(at: Vector3) -> Vector3:
	return _at(1.5) + UP * 0.5 if id == "fool_plate" and take.form == "bolt" else at


## The player's next spell, drawn and paid like the first.
func _second(symbols: Array, form: String, at: Vector3) -> void:
	await cast_pair(m, symbols, form, at, 0.33)
	if form == "beam":
		m.court.caster.unpress(m.court.caster.wand_hand())


## At the figure he left behind, not at him.
func _late_shot() -> void:
	var c: Node = cast_
	await until(HZ, func(): return not is_instance_valid(c) or c.told.has("delayed"))
	await _second(["square"], "bolt", m.wizard(1).f.torso.global_position)


func _act(t_: float) -> void:
	if t_ < 0.0:
		return
	var me: Variant = m.inputs[0]
	var foe := m.wizard(1).f
	match id:
		"rainbow":
			# He runs for it, straight up the arch that stands in his way, and down the other side.
			m.inputs[1].move_axis = Vector2(0.0, 1.0) if t_ > 0.9 and t_ < 1.7 else Vector2.ZERO
			# And he who made it comes over it after him.
			me.move_axis = Vector2(0.0, 1.0) if take.form == "bolt" and t_ > 0.35 and t_ < 4.0 else Vector2.ZERO
		"smoke_lid":
			# His head in it, he walks on, and there is the desk.
			if take.form == "bolt":
				m.inputs[1].move_axis = Vector2(0.0, 0.75) if t_ > 1.5 and t_ < 3.0 else Vector2.ZERO
		"stale_light":
			m.inputs[1].move_axis = Vector2(0.0, 0.62 if t_ > 0.12 and t_ < 2.3 else 0.0)
			if _once(0.45, "second") and take.form == "bolt":
				_late_shot()
		"amber_print":
			# He steps back out of himself; the figure stands between the two.
			m.inputs[1].move_axis = Vector2(0.0, -1.0) if t_ > 0.35 and t_ < 1.5 else Vector2.ZERO
			if take.form == "bolt" and _once(1.1, "second"):
				_second(["square"], "bolt", _at(2.5) + UP * 1.1)
		"dark_adapt":
			# The other stares at it, as anybody would. The caster knows what comes, and raises his Ward against it.
			var up_there: Vector3 = cast_.suns[0].at if is_instance_valid(cast_) and not cast_.suns.is_empty() else foe.torso.global_position
			if t_ > 0.5 and t_ < 4.0:
				aim_at(m, up_there, 1)
			if t_ > 2.3 and t_ < 3.9:
				aim_at(m, up_there)
			if _once(2.4, "ward"):
				me.press(1 - me.wand_hand())
			if _once(4.2, "ward_down"):
				me.unpress(1 - me.wand_hand())
		"fool_plate":
			if take.form == "bolt" and _once(0.5, "second"):
				_second(["square"], "bolt", _at(1.5) + UP * 0.5)
		"sundial":
			# Big as his shadow, he comes on.
			m.inputs[1].move_axis = Vector2(0.0, 0.7) if t_ > 2.1 and t_ < 3.0 else Vector2.ZERO
			# And he who did it to him thinks better of it.
			me.move_axis = Vector2(0.0, -0.8) if t_ > 2.5 and t_ < 3.4 else Vector2.ZERO
			if is_instance_valid(lamp_):
				var to := foe.torso.global_position + (Vector3(-2.1, 0.75, 0.5) if t_ > 0.15 else Vector3(-0.5, 3.0, 0.4))
				lamp_.global_position = lamp_.global_position.lerp(to, 0.05)
