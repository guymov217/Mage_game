extends "res://tests/pair_duel_kit.gd"
## A film of one real duel with the wide book (main.gd -- --probe film_pair_duel). Not in the gate. Both seats are the game's own duel
## bot: nothing is staged but the place and the camera. SEED, FROM and TO (seconds of the fight) choose the stretch that is drawn; with
## STILLS (a folder) and AT only those moments are, as PNG. With STILLS and no AT it only prints what the pairs did.
var m: DuelMatch
var cam: Camera3D
var stills := OS.get_environment("STILLS")
var from := float(OS.get_environment("FROM"))
var to := float(OS.get_environment("TO")) if OS.get_environment("TO") != "" else 60.0
var shots := Array(OS.get_environment("CLOSE").split_floats(",", false))     # when to cut to whoever is hit, and
var whose := Array(OS.get_environment("WHO").split(",", false))              # which seat that is
var _due := Array(OS.get_environment("AT").split_floats(",", false))
var _side := 1.0
var _eye := Vector3.INF
var _was := -1


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.6
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, _what: String) -> bool:
	return ok


func _run() -> void:
	var sd := int(OS.get_environment("SEED"))
	m = DuelMatch.start(self, {"seed": sd, "book": wide(), "round_s": 90.0, "headless": false, "max_rounds": 1, "bot_tier": 5, "foe": "bot",
		"arena": OS.get_environment("ARENA") if OS.get_environment("ARENA") != "" else "bell_market"})
	DuelBot.drive(m.court, m.casters[0], 5, DuelMatch.round_seed(sd, 1), {})
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 44.0
	add_child(cam)
	m.court.hits.landed.connect(func(ev: HitEvent, f: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if ev.has_meta(&"pair") and ev.caster_id != f.slot:
			print("FILM seed %d t %.2f seat %d hits %s with %s at %.1f m" % [sd, m.clock, ev.caster_id, p.part_name, ev.get_meta(&"pair"),
				m.wizard(0).f.torso.global_position.distance_to(m.wizard(1).f.torso.global_position)]))
	var u := pairs_of(m)
	u.said.connect(func(c: Node, e: String) -> void:
		if not c.has_meta(&"filmed"):
			c.set_meta(&"filmed", true)
			print("FILM seed %d t %.2f seat %d casts %s (%s)" % [sd, m.clock, c.source.slot, c.spec.subject + "+" + c.spec.payload, e]))
	while m.phase != "over" and m.clock < to:
		await get_tree().physics_frame
	print("FILM end %.2f %s" % [m.clock, m.last.get("cause", "")])
	get_tree().quit()


func _process(dt: float) -> void:
	if not is_instance_valid(m) or cam == null or m.phase not in ["fight", "beat"] or m.court.wizards.size() < 2:
		return
	if m.clock < from - 0.5:
		return
	_look(dt)
	if stills == "":
		if m.clock >= from and get_viewport().disable_3d:
			get_viewport().disable_3d = false
			print("FILM from frame %d" % Engine.get_frames_drawn())
	elif not _due.is_empty() and m.clock >= float(_due[0]):
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/duel_%05d.png" % [stills, roundi(at * 100.0)])
		get_viewport().disable_3d = true


func _look(dt: float) -> void:
	var a := m.wizard(0).f.torso
	var b := m.wizard(1).f.torso
	if not is_instance_valid(a) or not is_instance_valid(b):
		return
	var close := -1
	for i in shots.size():
		if m.clock >= float(shots[i]) and m.clock < float(shots[i]) + 1.5:
			close = int(whose[i])
	var mid := a.global_position.lerp(b.global_position, 0.5)
	var way := (b.global_position - a.global_position).slide(UP)
	var gap := way.length()
	way = way.normalized() if gap > 0.1 else Vector3.RIGHT
	var eye := Vector3.ZERO
	var spot := mid
	if close >= 0:
		var v := b if close == 1 else a
		var back := -way if close == 1 else way
		spot = v.global_position
		eye = spot + back * 1.5 + way.cross(UP) * _side * 3.0 + UP * 0.5
	else:
		# From behind the first one's shoulder, well to the side: both are in the picture and what flies crosses it.
		var off := maxf(lerpf(5.0, 5.6, _drawn_back()), gap * lerpf(0.8, 0.95, _drawn_back()))
		var best := _side
		for x: float in [_side, -_side] if OS.get_environment("STAY") == "" else []:     # (STAY: this side whatever stands before it)
			if _clear(_wide(mid, way, off, gap, x), a.global_position) and _clear(_wide(mid, way, off, gap, x), b.global_position):
				best = x
				break
		if best != _side:
			_side = best
			_eye = Vector3.INF
		eye = _wide(mid, way, off, gap, _side)
	if _was != close or not _eye.is_finite():
		_eye = eye
		_was = close
	_eye = _eye.lerp(eye, 1.0 - exp(-4.0 * dt))
	cam.global_position = _eye
	cam.look_at(spot + UP * (0.05 if close >= 0 else -0.1))
	cam.current = true


func _wide(mid: Vector3, way: Vector3, off: float, gap: float, side: float) -> Vector3:
	return mid - way * gap * lerpf(0.35, 0.22, _drawn_back()) + way.cross(UP) * side * off + UP * 1.1


func _clear(p: Vector3, at: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p, at, VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE)
	return m.court.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## The shot opens near and draws back as the two spread out.
func _drawn_back() -> float:
	return smoothstep(4.0, 8.0, m.clock)
