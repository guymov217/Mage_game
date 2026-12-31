extends "res://tests/pair_wave_kit.gd"
## Films and stills of the eight pairs of wave 1, team b (main.gd -- --probe film_wave1b; not in the gate). A real offline duel
## with the wide book, the spell drawn, paid and fired, the rival on his feet and moving; only the places and the camera are staged.
##   PAIRS=rainbow,amber_print   which takes (all of them by default)     FORM=wall   another form than the take's own
##   STILLS=<folder> AT=0.4,1.2  only these moments (seconds after the release), as PNG; without it a film, cut by the printed frames
const Fixtures := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
## where: the lane's middle; gap; aim (foe | ahead metres); eye and mark from the lane's middle (x along the lane, z beside it)
const TAKES := {
	"rainbow": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 5.0, "eye": Vector3(1.6, 1.7, 8.2), "mark": Vector3(3.6, 1.35, 0.0), "fov": 50.0, "secs": 5.4, "foe": "pace"},
	"amber_print": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 5.0, "eye": Vector3(1.4, 1.5, 4.4), "mark": Vector3(2.6, 1.0, 0.0), "fov": 46.0, "secs": 5.6, "foe": "pace"},
	"dark_adapt": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 6.0, "eye": Vector3(-1.2, 1.9, 7.4), "mark": Vector3(1.6, 1.7, 0.0), "fov": 56.0, "secs": 5.8, "foe": "pace"},
	"smoke_lid": {"form": "bolt", "seats": 4, "arena": "library", "z": 0.0, "gap": 3.4, "eye": Vector3(0.4, 2.35, 5.0), "mark": Vector3(0.4, 1.25, 0.0), "fov": 50.0, "secs": 5.6, "foe": "pace"},
	"fool_plate": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 6.0, "eye": Vector3(1.0, 1.5, 5.0), "mark": Vector3(2.4, 0.9, 0.0), "fov": 46.0, "secs": 5.0, "foe": "still"},
	"lens_parade": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 9.0, "eye": Vector3(1.6, 1.5, 6.0), "mark": Vector3(2.8, 1.1, 0.0), "fov": 52.0, "secs": 4.4, "foe": "still"},
	"stale_light": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 6.0, "eye": Vector3(0.8, 1.6, 6.4), "mark": Vector3(2.4, 1.0, 0.0), "fov": 50.0, "secs": 5.2, "foe": "pace"},
	"sundial": {"form": "bolt", "arena": "library", "z": 0.0, "gap": 5.4, "eye": Vector3(1.0, 2.1, 5.6), "mark": Vector3(2.6, 0.9, 0.0), "fov": 50.0, "secs": 5.4, "foe": "still"},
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
			for form: String in (["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"] if n.get_slice_count(":") < 2 else [n.get_slice(":", 1)]):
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
	if _alive_ms > 0 and Time.get_ticks_msec() - _alive_ms > 240000:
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
			print("  %.1f foe (%.2f %.2f %.2f) %s J%.0f  me (%.2f %.2f) %s %s" % [since, p.x, p.y, p.z, o.state, o.blood if "blood" in o else 0.0, e.x, e.y, m.wizard(0).f.state, _new_words()])
	var foe := m.wizard(1)
	if not is_instance_valid(foe) or not foe.f.alive:
		return
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	if take.foe == "pace":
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

func _stage() -> void:
	match id:
		"fool_plate":
			# He stands behind a table of the hall, as a man in trouble does.
			var foe := m.wizard(1).f
			var best: Breakable = null
			for b: Breakable in Breakable.all:
				if is_instance_valid(b) and not b.broken and not b.masonry and b.kind == "wood" and (best == null or b.global_position.distance_to(_at(1.6)) < best.global_position.distance_to(_at(1.6))):
					best = b
			if best != null:
				print("FILM table ", best.model, " at ", best.global_position - _at(0))
				best.global_position = _at(1.7)
				foe.teleport(_at(3.0), true)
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
	lamp_.global_position = m.wizard(1).f.torso.global_position + Vector3(-0.2, 3.0, -0.6)


func _goal(at: Vector3) -> Vector3:
	return _at(1.7) + UP * 0.5 if id == "fool_plate" and take.form == "bolt" else at


## The player's next spell, drawn and paid like the first.
func _second(symbols: Array, form: String, at: Vector3) -> void:
	await cast_pair(m, symbols, form, at)
	if form == "beam":
		m.court.caster.unpress(m.court.caster.wand_hand())


func _act(t_: float) -> void:
	if t_ < 0.0:
		return
	var me := m.inputs[0]
	var foe := m.wizard(1).f
	match id:
		"rainbow":
			me.move_axis = Vector2(0.0, 1.0) if t_ > 0.4 and t_ < 4.2 else Vector2.ZERO
		"stale_light":
			m.inputs[1].move_axis = Vector2(1.0 if t_ < 2.4 else 0.0, 0.0)
			if _once(0.02, "second") and take.form == "bolt":
				_second(["square"], "bolt", foe.torso.global_position)
		"amber_print":
			m.inputs[1].move_axis = Vector2(0.8 if t_ < 1.7 else 0.0, 0.0)
			if take.form == "bolt" and _once(2.0, "second"):
				_second(["square"], "bolt", _at(2.5) + UP)
		"fool_plate":
			if take.form == "bolt" and _once(0.7, "second"):
				_second(["square"], "bolt", _at(1.7) + UP * 0.5)
		"sundial":
			if is_instance_valid(lamp_):
				var to := foe.torso.global_position + (Vector3(-2.6, 0.9, -0.4) if t_ > 0.15 else Vector3(-0.2, 3.0, -0.6))
				lamp_.global_position = lamp_.global_position.lerp(to, 0.05)
