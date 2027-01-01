extends "res://tests/pair_duel_kit.gd"
## The torn floor on film (main.gd -- --probe film_passage; not a suite). An ordinary duel: the spell is drawn with the hand, read, paid,
## aimed and fired; the rival walks by his own stick. Only the bystander's eye is added.
##   PAIR=gravity+space FORM=bolt SEED=7 ARENA=courtyard WALK=0.5 QUALITY=high   ME=x,z HIM=x,z
##   VIEW=side|wide|down|close|floor|roof|own    one take, "CUT in/out" are the frames ffmpeg keeps (with --write-movie)
##   STILLS=dir AT=0.1,0.5,.. EYES=side,wide,..   no film: the world stops at each time (s after the opening) and every eye takes a picture
##   SINCE=landed  AT counts from the landing, and from 50 on from his getting up (50.5: half a second after)
##   ACT=leg: after the landing he gets up and walks on the leg he has left; the eye goes with him (VIEW=side|leg, FROM=pass: roll only from there)
##   ROLL=walk WALKEYE=1.3,0.8,0.45,0.32,42     the film begins as he walks; where the eye stands then (out, before him, up, the height looked at, the angle)
##   WITH={"land_crush_m":[0.03,0,0,0]}          other numbers of lab.freefall, to compare by
##   GO=1                                       on his feet again he walks on
##   DO=dash|ward|lift|arcane                    what the victim, or somebody, does about it
var m: DuelMatch
var eyes: Camera3D
var watched: Fighter
var stick := Vector2.ZERO
var gaze := Vector3.INF
var frame := 0
var rolling := false
var seen := {}
var trace := false
var seen_at := {}
var ahead := Vector3.FORWARD
var side := Vector3.RIGHT
var spot := Vector3.ZERO
var opened := -1.0
var landed := -1.0
var walking := -1.0
var _flank := float(_env("FLANK", "0"))
var _eye_at := Vector3.INF
var _lamp: OmniLight3D
var _eye_to := Vector3.ZERO
var now := 0.0
var _up_at := INF


func check(ok: bool, what := "") -> bool:
	print("FILM ", "ok " if ok else "BAD ", what)
	return ok


func _env(k: String, d: String) -> String:
	var v := OS.get_environment(k)
	return v if v != "" else d


func _at(k: String, d: Vector3) -> Vector3:
	var a := _env(k, "").split_floats(",")
	return Vector3(a[0], 0, a[1]) if a.size() == 2 else d


func frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func draw(c: Courtyard, st: Stroke, h := R) -> void:
	await _pen(c.caster, st, h)


func _pen(ci: CasterInput, st: Stroke, h: int) -> void:
	ci.press(h)
	var i := 1
	var n := 0
	while n / 120.0 < maxf(st.released_at, st.times[-1]) or i < st.size():
		n += 1
		while i < st.size() and st.times[i] <= n / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(h)
	await get_tree().physics_frame


func _roll(on: bool) -> void:
	if on == rolling:
		return
	rolling = on
	get_viewport().disable_3d = not on
	print("CUT ", "in " if on else "out ", frame)


func _place(me: Vector3, him: Vector3) -> void:
	m.wizard(0).f.teleport(_at("ME", me), true)
	m.wizard(1).f.teleport(_at("HIM", him), true)
	await Kit.steps(self, 60)
	aim_at(m, m.wizard(1).f.torso.global_position)
	await Kit.steps(self, 4)


func _signs(pair: String) -> Array:
	return Array(pair.split("+")).map(func(s): return Grammar.school(s).symbol)


func _charge(pair: String, form: String) -> void:
	m.casters[0].pool.mana = Tuning.f("mana.max")
	var syms := _signs(pair)
	aim_at(m, m.wizard(1).f.torso.global_position)
	await draw_until(m.court, m.casters[0], syms, form, func(first: int) -> Stroke: return pair_stroke(m, syms, form, float(_env("SIZE", "0.23")), first))
	print("FILM drawn ", pair, " ", form, " charged ", m.court.caster.charged(), " mana ", m.casters[0].pool.mana, " frame ", frame)


func _fire(at: Callable, hold := false, aim := 24) -> void:
	var ci := m.court.caster
	for i in aim:
		aim_at(m, at.call())
		await Kit.steps(self, 1)
	print("FILM fired frame ", frame)
	ci.press(ci.wand_hand())
	if not hold:
		ci.unpress(ci.wand_hand())
	await Kit.steps(self, 1)


func _told(what: String, most := 240) -> bool:
	return await until(most, func(): return seen.has(what))


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	trace = _env("TRACE", "") != ""
	get_viewport().disable_3d = true
	Engine.max_physics_steps_per_frame = 8
	if _env("QUALITY", "") != "":
		var all: Dictionary = (Save.get_value("settings", {}) as Dictionary).duplicate()
		all["quality"] = _env("QUALITY", "high")
		Save.set_value("settings", all)
	_run.call_deferred()


func _physics_process(dt: float) -> void:
	if get_tree().paused or not is_instance_valid(m) or m.phase != "fight" or m.court.wizards.size() < 2:
		return
	now += dt
	var f := m.wizard(1).f
	if not is_instance_valid(f) or not f.alive:
		return
	if _env("GO", "") != "" and seen.has("landed") and f.state == "stand":
		stick = Vector2(0, -1)       # (on his feet again he goes on: how he goes is the end of the picture)
	m.inputs[1].move_axis = stick
	aim_at(m, gaze if gaze.is_finite() else m.wizard(0).f.torso.global_position, 1)
	var u := pairs_of(m)
	if u != null and is_instance_valid(u.last):
		for what: String in u.last.told:
			if str(u.last.told[what]) != str(seen.get(what, "")):
				if not seen.has(what):
					seen_at[what] = now
				seen[what] = str(u.last.told[what])
				print("FILM note ", what, " frame ", frame, " t ", snappedf(u.last.age, 0.01), " ", str(u.last.told[what]).left(90))
		if landed < 0.0 and u.last.told.has("landed"):
			landed = now
		if opened < 0.0 and u.last.told.has("open"):
			opened = now
	if landed >= 0.0 and f.state != "stand":
		_up_at = now
	if trace and opened >= 0.0 and int(now * 120.0) % 6 == 0 and now - opened < 7.5:
		var low := INF
		for p: VoxelPart in f.parts:
			if not p.severed:
				low = minf(low, p.global_position.y - p.half_ext.y)
		for n: String in ["shinL", "shinR"]:
			var b: VoxelPart = f.by_name.get(n)
			if b != null and b.fractured:
				print("BONE ", n, " ", b.bone_dir.snappedf(0.01), " left ", b.bone_out_left(), " bend ", b.kink)
		print("TRACE t ", snappedf(now - opened, 0.01), " y ", snappedf(f.torso.global_position.y, 0.01), " low ", snappedf(low, 0.01), " vy ", snappedf(f.torso.linear_velocity.y, 0.1), " up ", snappedf(f.torso.global_transform.basis.y.y, 0.01), " ", f.state, " ", f.lame, " air ", snappedf(f.air.k, 0.01) if f.air != null else 0.0, " hit ", f.on_ground, " blood ", snappedf(f.blood, 0.1))


## The side of his way on which nothing stands between him and the eye, for the next steps he takes.
func _clear_side(p: Vector3) -> float:
	var space := watched.get_world_3d().direct_space_state
	var best := 1.0
	var most := -1
	for k: float in [1.0, -1.0]:
		var free := 0
		for go: float in [0.0, 0.6, 1.2, 1.8, 2.4]:
			for y: float in [-0.75, -0.3, 0.3]:
				var a := Vector3(p.x, p.y + y, p.z) + ahead * go
				var b := Vector3(p.x, 0.95, p.z) + side * 3.6 * k + ahead * (go + 0.9)
				var q := PhysicsRayQueryParameters3D.create(b, a, 0xFFFFFFFF & ~VoxelPart.LAYER_BODY)
				free += int(space.intersect_ray(q).is_empty())
		print("FILM side ", k, " free ", free)
		if free > most:
			most = free
			best = k
	return best


## The leg film's own eye: the side view, close enough that he fills half of it; the shin as it goes; then beside him as he limps.
func _leg_eye(dt: float) -> void:
	var p := watched.torso.get_global_transform_interpolated().origin
	var flat := Vector3(p.x, 0.0, p.z)
	var from: Vector3
	var to: Vector3
	var fast := 9.0
	if _env("VIEW", "side") == "leg" and (landed < 0.0 or (watched.state == "down" and now - landed < 1.6)):
		eyes.fov = 40.0
		# (EYE: out to the flank, before him, up, the height looked at, the angle.)
		var e := _env("EYE", "1.95,0.95,0.85,0.42,40").split_floats(",")
		eyes.fov = e[4]
		from = spot + side * e[0] * (1.0 if _flank == 0.0 else _flank) + ahead * e[1] + Vector3.UP * e[2]
		to = spot + Vector3.UP * e[3]
	elif landed < 0.0 or (watched.state == "down" and now - landed < 1.6):
		eyes.fov = 50.0
		from = spot + side * 4.1 * (1.0 if _flank == 0.0 else _flank) + ahead * 0.7 + Vector3.UP * 1.45
		to = spot + Vector3.UP * 1.72
	else:
		fast = 2.6
		eyes.fov = 44.0
		if _flank == 0.0:
			_flank = _clear_side(p)
			if _flank < 0.0:
				_eye_at = Vector3.INF
		from = flat + side * 3.3 * _flank + ahead * 0.9 + Vector3.UP * 0.95
		to = flat + Vector3.UP * 0.88
		var w := _env("WALKEYE", "").split_floats(",")
		if w.size() == 5:
			fast = 9.0
			eyes.fov = w[4]
			from = flat + side * w[0] * _flank + ahead * w[1] + Vector3.UP * w[2]
			to = flat + ahead * 0.1 + Vector3.UP * w[3]
	if not _eye_at.is_finite():
		_eye_at = from
		_eye_to = to
	_eye_at = _eye_at.lerp(from, 1.0 - exp(-fast * dt))
	_eye_to = _eye_to.lerp(to, 1.0 - exp(-fast * dt))
	eyes.global_position = _eye_at
	eyes.look_at(_eye_to)
	eyes.make_current()
	# (A little light on him, from the eye's side: the court is dark.)
	if _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.light_color = Color(1.0, 0.86, 0.7)
		_lamp.light_energy = float(_env("LAMP", "1.1"))
		_lamp.omni_range = 7.0
		_lamp.shadow_enabled = false
		add_child(_lamp)
	_lamp.global_position = _eye_at.lerp(_eye_to, 0.3) + Vector3.UP * 1.3


## QUAD=legl,legr,legf,legb: four eyes in one picture (to judge by, not to show): on the place where he lands, then with him.
## brk, brf, brb, brn: round the leg that broke: from its own side, from before it, from behind it; the whole man from there. (Stills too.)
const ROUND := {"brk": [1.7, 0.2, 0.5, 0.32, 44.0], "brf": [1.1, 1.3, 0.55, 0.32, 44.0], "brb": [1.1, -1.3, 0.6, 0.32, 44.0], "brn": [3.1, 0.9, 1.0, 0.85, 44.0], "brc": [1.1, 0.75, 0.4, 0.26, 36.0]}
var _four := {}
func _quad() -> void:
	var names := _env("QUAD", "").split(",")
	if _four.is_empty():
		var layer := CanvasLayer.new()
		add_child(layer)
		var whole := Vector2i(get_viewport().get_visible_rect().size)
		for i in names.size():
			var box := SubViewportContainer.new()
			box.position = Vector2(whole / 2) * Vector2(i % 2, i / 2)
			layer.add_child(box)
			var v := SubViewport.new()
			v.size = whole / 2
			v.world_3d = get_viewport().find_world_3d()
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			box.add_child(v)
			var c := Camera3D.new()
			c.near = 0.04
			v.add_child(c)
			_four[names[i]] = c
	var p := watched.torso.get_global_transform_interpolated().origin
	var base := spot if landed < 0.0 or now - landed < 1.5 else Vector3(p.x, 0.0, p.z)
	for n: String in names:
		var q: Array = {"legr": [2.1, 0.3, 0.75, 0.4, 46.0], "legl": [-2.1, 0.3, 0.75, 0.4, 46.0], "legf": [0.9, 2.0, 1.1, 0.4, 46.0], "legb": [-1.3, 1.6, 0.7, 0.4, 46.0],
			"farl": [-3.3, 0.9, 0.95, 0.88, 44.0]}.get(n, [])
		if q.is_empty():
			q = ROUND[n]
			var out := _out()
			(_four[n] as Camera3D).fov = q[4]
			(_four[n] as Camera3D).global_position = base + out * float(q[0]) + ahead * float(q[1]) + Vector3.UP * float(q[2])
			(_four[n] as Camera3D).look_at(base + Vector3.UP * float(q[3]))
			continue
		(_four[n] as Camera3D).fov = q[4]
		(_four[n] as Camera3D).global_position = base + side * float(q[0]) + ahead * float(q[1]) + Vector3.UP * float(q[2])
		(_four[n] as Camera3D).look_at(base + Vector3.UP * float(q[3]))


## The side of the leg that broke, where the eyes stand: as he came down, and as he goes.
func _out() -> Vector3:
	if not _four.has("out") or watched.state == "stand":
		_four["out"] = watched.torso.global_basis.x.slide(Vector3.UP).normalized() * (-1.0 if String(seen.get("leg_broken", seen.get("landed_on", "shinR"))).ends_with("R") else 1.0)
	return _four.out


func _process(_dt: float) -> void:
	frame += 1
	if _env("QUAD", "") != "" and is_instance_valid(watched) and is_instance_valid(watched.torso):
		if rolling:
			_quad()
			get_viewport().disable_3d = true
		return
	if is_instance_valid(eyes) and is_instance_valid(watched) and is_instance_valid(watched.torso) and _env("ACT", "") == "leg":
		_leg_eye(_dt)
		return
	if is_instance_valid(eyes) and is_instance_valid(watched) and is_instance_valid(watched.torso) and _env("STILLS", "") == "":
		_look(_env("VIEW", "side"))


## Where each eye stands: metres to the side of the line between them, toward the caster, over the floor; what it looks at; its lens.
func _look(which: String) -> void:
	var p: Array = {
		"side": [4.7, 0.9, 1.55, 1.75, 58.0], "wide": [12.0, 0.6, 2.3, 1.7, 34.0], "down": [1.9, 1.6, 4.9, 0.2, 58.0],
		"close": [2.5, 0.7, 0.75, 0.62, 52.0], "floor": [2.3, 0.6, 0.55, 0.35, 48.0], "roof": [2.6, 0.8, 1.7, 3.0, 52.0],
		"pit": [1.75, 0.9, 1.75, -0.35, 62.0], "land": [2.7, 1.1, 0.95, 0.55, 50.0],
		"legr": [2.1, 0.3, 0.75, 0.4, 46.0], "legl": [-2.1, 0.3, 0.75, 0.4, 46.0], "legf": [0.9, 2.0, 1.1, 0.4, 46.0], "legb": [1.3, -1.6, 1.3, 0.35, 46.0]}.get(which, [])
	if which == "own":
		for c: Node in get_tree().root.find_children("MagisterCam*", "Camera3D", true, false):
			if c is MagisterCam and (c as MagisterCam).wizard == m.wizard(1):
				(c as Camera3D).make_current()
				return
		p = [0.55, -2.7, 2.1, 1.1, 62.0]
	if ROUND.has(which):
		var q: Array = ROUND[which]
		var at := watched.torso.global_position.slide(Vector3.UP)
		eyes.fov = q[4]
		eyes.global_position = at + _out() * float(q[0]) + ahead * float(q[1]) + Vector3.UP * float(q[2])
		eyes.look_at(at + Vector3.UP * float(q[3]))
		eyes.make_current()
		return
	var o := _env("EYE", "").split_floats(",")
	if o.size() == 5:
		p = Array(o)
	eyes.fov = p[4]
	eyes.global_position = spot + side * float(p[0]) + ahead * float(p[1]) + Vector3.UP * float(p[2])
	eyes.look_at(spot + Vector3.UP * float(p[3]))
	eyes.make_current()


func _duel() -> void:
	var with := JSON.parse_string(_env("WITH", "{}")) as Dictionary
	for k: String in with:
		(Tuning.entry("lab.freefall").value as Dictionary)[k] = with[k]
	Tuning.entry("party.first_s").value = 80.0     # (none of the room's own events in the picture)
	m = await lab_match([], {"headless": false, "seed": int(_env("SEED", "7")), "school_lab": false, "party": true, "foe": "still", "book": wide(),
		"probe": true, "first_matches": false, "arena": _env("ARENA", "courtyard"), "round_s": 90.0, "final_test_at_s": 89.0})
	m.process_mode = Node.PROCESS_MODE_PAUSABLE     # (this probe goes on while the world stands still for a picture; the men must not push on in it: they were thrown 8 m up)
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false


func _stand() -> void:
	watched = m.wizard(1).f
	spot = watched.torso.global_position.slide(Vector3.UP)
	ahead = (m.wizard(0).f.torso.global_position - spot).slide(Vector3.UP).normalized()
	side = ahead.cross(Vector3.UP) * float(_env("SIDE", "1"))
	eyes = Camera3D.new()
	eyes.near = 0.04
	add_child(eyes)
	if _env("VIEW", "") == "own":
		var c := MagisterCam.attach(m.wizard(1), false)
		c.yaw = m.wizard(1).face_yaw


func _stills() -> void:
	var dir := _env("STILLS", "")
	var names := _env("EYES", "side").split(",")
	await _told("marker", 600)
	var mark := now
	_look(names[0])                  # (the passage knows whose eye it is drawn for before the world stands still)
	for want: float in _env("AT", "0.2").split_floats(","):
		if _env("SINCE", "") != "":
			await until(1800, func(): return landed >= 0.0 and now - landed >= want if want < 50.0 else watched.state == "stand" and seen.has("landed") and now - float(_up_at) >= want - 50.0)
		elif want < 0.0:
			await until(400, func(): return now - mark >= 0.6 + want)
		else:
			await until(700, func(): return opened >= 0.0 and now - opened >= want)
		get_tree().paused = true
		get_viewport().disable_3d = false
		for n: String in names:
			_look(n)
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%+05.2f.png" % [dir, n, want])
			if _env("STATS", "") != "" and n == names[0]:
				await _stats("%s %+05.2f" % [n, want])
		if trace:
			print("FILM eye ", get_viewport().get_camera_3d().global_position.snappedf(0.01))
			for p: VoxelPart in watched.parts:
				print("FILM part ", p.part_name, " ", (p.global_position - spot).snappedf(0.01), " up ", p.global_basis.y.snappedf(0.01), " half ", p.half_ext.snappedf(0.01))
		print("FILM still ", want, " ", watched.state, " y ", snappedf(watched.torso.global_position.y, 0.01))
		get_viewport().disable_3d = true
		get_tree().paused = false


## What the passage costs this picture: the same standing world with it and without it (draw calls, triangles, this machine's drawing time).
func _stats(what: String) -> void:
	var v := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(v, true)
	var holes := get_tree().root.find_children("Passage*", "Node3D", true, false)
	var line := ""
	for on: bool in [true, false]:
		for h: Node3D in holes:
			h.visible = on
		var ms := 0.0
		for i in 8:
			await RenderingServer.frame_post_draw
			if i > 2:
				ms += (RenderingServer.viewport_get_measured_render_time_gpu(v) + RenderingServer.viewport_get_measured_render_time_cpu(v)) / 5.0
		line += "  %s: draws %d  triangles %d  %.1f ms" % ["with" if on else "without", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ms]
	for h: Node3D in holes:
		h.visible = true
	print("STATS ", what, " passages ", holes.size(), " second bodies ", preload("res://scripts/duel/passage.gd").second_drawings, line)


func _run() -> void:
	await _duel()
	var z := float(_env("LANE", "-5.7"))
	await _place(Vector3(-4.9, 0, z), Vector3(0.0, 0, z))
	if _env("BARE", "") != "":
		await _bare()
		return
	await _charge(_env("PAIR", "gravity+space"), _env("FORM", "bolt"))
	_stand()
	var walk := float(_env("WALK", "0"))
	stick = Vector2(0, walk) if _env("STRAFE", "") == "" else Vector2(walk, 0)
	if walk > 0.0:
		await Kit.steps(self, 20)
	if _env("STILLS", "") == "" and _env("FROM", "") == "" and _env("ROLL", "") == "":
		_roll(true)
	var aim := float(_env("AHEAD", "0"))
	await _fire(func(): return m.wizard(1).f.torso.global_position.slide(Vector3.UP) + ahead * aim + Vector3.UP * 0.02)
	if walk > 0.0:
		get_tree().create_timer(float(_env("WALK_S", "0.55")), false, true).timeout.connect(func(): stick = Vector2.ZERO)
	var does := _env("DO", "")
	if does != "":
		_answer(does)
	if _env("STILLS", "") != "":
		await _stills()
	else:
		await _told("open", 300)
		if _env("FROM", "") != "":
			await until(400, func(): return int(seen.get("passes", "0")) >= int(_env("FROM", "4")))
			_roll(true)
		if _env("ACT", "") == "leg" and _env("LAST", "") == "":
			await _told("landed", 300)
			await until(900, func(): return watched.state == "down")
			await until(1200, func(): return watched.state == "stand")
			print("FILM up frame ", frame, " t ", snappedf(now - landed, 0.01))
			await Kit.steps(self, 40)
			walking = now
			_roll(true)
			stick = Vector2(0, 1)
			await Kit.steps(self, int(float(_env("LIMP_S", "3.6")) * 120.0))
			_roll(false)
			print("FILM end frame ", frame, " ", watched.state, " notes ", seen)
			get_tree().quit()
			return
		await Kit.steps(self, int(float(_env("LAST", "3.4")) * 120.0))
	_roll(false)
	print("FILM end frame ", frame, " ", watched.state, " alive ", watched.alive, " blood ", snappedf(watched.blood, 0.1), " notes ", seen)
	get_tree().quit()


## BARE=rip,snap,walk   STILLS=dir   no spell: his leg alone, as he stands. rip: the robe away from it, snap: broken, walk: on his way.
func _bare() -> void:
	const BrokenLeg := preload("res://scripts/fighter/broken_leg.gd")
	_stand()
	var does := _env("BARE", "").split(",")
	var p: VoxelPart = watched.by_name.shinL
	seen["leg_broken"] = "shinL"
	if "snap" in does:
		var c: Dictionary = Tuning.value("lab.freefall")
		BrokenLeg.snap(watched, p, float(c.break_J), int(c.break_level), float(c.break_bend))
		BrokenLeg.show(watched, p)
	elif "rip" in does:
		BrokenLeg.rip(watched, p)
	await Kit.steps(self, 60)
	watched.teleport(watched.torso.global_position.slide(Vector3.UP) + ahead * 1.3, true)
	await Kit.steps(self, 90)
	if "walk" in does:
		stick = Vector2(0, 1)
	for shot in 4 if "walk" in does else 1:
		await Kit.steps(self, 60)
		get_tree().paused = true
		get_viewport().disable_3d = false
		for n: String in _env("EYES", "brc,brk").split(","):
			_look(n)
			for i in 2:
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%d_%s.png" % [_env("STILLS", ""), shot, n])
		get_viewport().disable_3d = true
		get_tree().paused = false
	get_tree().quit()


func _answer(what: String) -> void:
	if what == "ward":
		m.inputs[1].press(1 - m.inputs[1].wand_hand())
		return
	await _told("passes", 500)
	await Kit.steps(self, int(float(_env("DO_AT", "0.25")) * 120.0))
	var c: Node = pairs_of(m).last
	match what:
		"dash": print("FILM dash ", DuelDodge.of_fighter(watched).dodge(side))
		"lift": pairs_of(m).touch("levitation", "push", c.wells[0].at)
		"arcane": pairs_of(m).touch("arcane", "blunt", c.wells[0].at)
