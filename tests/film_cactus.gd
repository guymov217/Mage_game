extends Node
## A film of the old cactus (main.gd -- --probe film_cactus). Not in the gate. A social greenhouse for two, the seats driven by a
## script through the same buttons and mouse motion as a player: the throw is a drawn C, let go on the view of its caster; the
## cactus, the flights, who meets whom and whose head the flower finds are the game's own. Only the starting places, the camera
## and the hidden HUD are ours. STILLS=folder AT=ages after the touch (s): only those moments, as pictures (-9: before anything happened).
## HALL=seats TURN=radians HAND=1: another hall, both turned that far round it, he thrown by hand (for pictures).
## VIEWS="x,y,z,x,y,z,fov;..." (eye and spot from its foot): each of them from these besides the film's own camera.
const Bells := preload("res://tests/bell_throw_kit.gd")
const START_S := 5.0
var FROM := -PI * 0.5 + 0.10 + float(OS.get_environment("TURN"))         # where he flies from, round it (rad)
var HER := Vector3(-4.1, 0, 0.75).rotated(Vector3.UP, float(OS.get_environment("TURN")))

var stills := OS.get_environment("STILLS")
var _due := Array(OS.get_environment("AT").split_floats(",", false))
var m: DuelMatch
var cam: Camera3D
var b: Variant
var pens: Array[BotHand] = []
var _plan := {}
var _grip_at := INF
var _touch := INF
var _eye := Vector3.INF
var _spot := Vector3.ZERO
var _shot := -1
var _told := ""
var _busy := false


func _ready() -> void:
	process_priority = 1000
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.8
	get_viewport().disable_3d = true
	_run.call_deferred()


func _say(what: String) -> void:
	print("FILM t %.2f age %.2f %s" % [m.clock, _age(), what])


func _age() -> float:
	return m.clock - _touch if _touch < INF else -1.0


static func _round(a: float, r: float) -> Vector3:
	return Vector3(sin(a) * r, 0, cos(a) * r)


func _run() -> void:
	seed(12)
	var looks := []
	for q in 2:
		var look := LookData.random(90 + q)
		look.robe = ["forest", "wine"][q]
		look.trim = LookData.nearest_trim(look.robe, look.trim)
		looks.append(look)
	m = DuelMatch.start(self, {"mode": "bot", "foe": "bot", "training": true, "party": true, "players": maxi(2, int(OS.get_environment("HALL"))), "arena": "greenhouse", "seed": 12,
		"round_s": 45.0, "max_rounds": 1, "probe": true, "room_looks": looks if OS.get_environment("HALL") == "" else [], "headless": DisplayServer.get_name() == "headless"})
	for bot: DuelBot in m.training_bots:
		bot.set_physics_process(false)
	if is_instance_valid(m.bot):
		m.bot.set_physics_process(false)
	m._fight()
	for q in 2:
		var ci: CasterInput = m.inputs[q]
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
		pens.append(BotHand.new(700 + q))
	for layer in m.court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	b = m.court.things.things[0]
	m.court.get_node("PartyRules").set_physics_process(false)      # (the arena's own pulse is not in this story)
	m.clock = START_S - 1.2
	_say("signs %s, seats %s" % [m.court.relics.signs.map(func(s): return s.home - b.position), m.court.spawns.map(func(s): return s.position - b.position)])
	_place(0, HER, Vector3.ZERO)                                    # she throws
	var off := OS.get_environment("HIM").split_floats(",", false)        # (to try: how far out he stands, how far round, turned by)
	_place(1, _round(FROM + (off[1] if off.size() > 2 else 0.0), off[0] if off.size() > 2 else 2.8), Vector3.ZERO)                     # him: he has come to look at it
	m.cams[1].yaw += off[2] if off.size() > 2 else 0.0
	m.court.knock.pushed.connect(func(f: Fighter, i: Dictionary):
		if i.get("grip", false):
			_grip_at = minf(_grip_at, m.clock)
		_say("push slot %d tier %d dv %.2f %s" % [f.slot, i.tier, i.dv, "grip" if i.get("grip", false) else ""]))
	while m.phase == "fight" and m.clock < 40.0:
		if _touch == INF and b.state == 2:
			_touch = m.clock
			_say("TOUCH row %s, he is at %s, his head up %.2f, by his back %s" % [m.court.things.capture(), Knockback.com(m.wizard(1).f) - b.position, m.wizard(1).f.torso.global_basis.y.y, b.by_back()])
		if _touch == INF and m.clock > START_S + 7.0 or _age() > 6.8:
			break
		for q in 2:
			_play(q)
		var now := "wears %d  %s %s" % [b.wearer(), m.court.wizards.map(func(w): return snappedf(w.f.torso.global_position.y, 0.05)), m.court.wizards.map(func(w): return w.f.state)]
		if Engine.get_physics_frames() % 24 == 0 and now != _told:
			_told = now
			_say(now)
		await get_tree().physics_frame
	_say("end, spans %s, log %s" % [m.court.things.spans, m.court.things.log_])
	get_tree().quit()


func _place(q: int, at: Vector3, to: Vector3) -> void:
	m.wizard(q).f.teleport(b.position + at, true)
	if is_instance_valid(m.wizard(q).hat):
		m.wizard(q).hat._seen = false      # (being set down here is no jolt: it stays on)
	m.cams[q].yaw = Bells.yaw_to(at, to)
	m.cams[q].pitch = 0.0


func _turn(q: int, at: Vector3, deg_s := 420.0) -> bool:
	return BotAim.turn(m.inputs[q], at, Vector2.ZERO, deg_s, 1.0 / Engine.physics_ticks_per_second)


func _play(q: int) -> void:
	var ci: CasterInput = m.inputs[q]
	var me := m.wizard(q).f
	var age := _age()
	if not me.alive:
		return
	var tip: Vector3 = b.to_global(b.at(2.4, clampf(age, 0.0, b.num("snap_s"))).origin)
	if q == 0 and OS.get_environment("HAND") != "" and age < 0.0:       # (pictures only: thrown by hand)
		if not _plan.has(q) and m.clock >= START_S:
			_plan[q] = "fired"
			_grip_at = m.clock
			var he := m.wizard(1).f
			var dir: Vector3 = (b.position - he.torso.global_position).slide(Vector3.UP).normalized()
			he.untouchable = false
			Knockback._throw(m.court.knock, he, dir * 7.0 + Vector3.UP * 1.2, {"P": 0.0, "dv": 7.0, "tier": Knockback.DOWN, "dir": dir, "at": he.torso.global_position,
				"blast": false, "tk": true, "school": "telekinesis", "thrower": 0})
		return
	if q == 0:
		if not _plan.has(q) and m.clock >= START_S + 0.1:
			m.casters[q].pool.mana = Tuning.f("mana.max")
			if pens[q].start(ci, {"symbols": ["C"], "ending": "bolt", "size": 0.37, "noise": 0.2, "charge_s": 0.0, "speed": 1.7, "feint": false, "echo": false}, get_viewport().get_visible_rect().size, 0.0):
				_plan[q] = "draw"
		if _plan.get(q, "") == "draw":
			if pens[q].advance(ci) != "":
				_plan[q] = "aim"
			return
		if _plan.get(q, "") == "aim":
			if _turn(q, m.wizard(1).f.torso.global_position) and m.clock > START_S + 1.1 and ci.charged():
				ci.press(ci.wand_hand())
				ci.unpress(ci.wand_hand())
				_plan[q] = "fired"
				_say("she fires")
		elif age < 0.0:
			var way: Vector3 = (b.position - m.wizard(1).f.torso.global_position).slide(Vector3.UP).normalized()
			_turn(q, ci.cam.global_position + way * 9.0 + Vector3.DOWN * 0.4)
		elif me.state == "stand" and age > 3.0:
			_turn(q, m.wizard(1).f.torso.global_position + Vector3.UP * 0.5, 200.0)
		return
	ci.move_axis = Vector2.ZERO
	if me.state == "stand" and age > 2.5:
		_turn(q, cam.global_position + Vector3(0.6, 0.0, 0.0), 260.0)               # (dignified)


func _process(dt: float) -> void:
	if cam == null or b == null or m.clock < START_S - 0.4:
		return
	if not _busy:
		_look(dt)
	for c: MagisterCam in m.cams:
		c._ui.visible = false
	if stills == "":
		if m.clock > START_S + 0.65 and get_viewport().disable_3d:
			get_viewport().disable_3d = false
			_say("from frame %d" % Engine.get_frames_drawn())
	elif not _busy and not _due.is_empty() and (_age() >= float(_due[0]) and _touch < INF or (float(_due[0]) < 0.0 and _grip_at < INF) or float(_due[0]) < -5.0):
		var at := float(_due.pop_front())
		_busy = true
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/b_%05d.jpg" % [stills, roundi(at * 100.0) + 1000], 0.9)
		var k := 0
		for view: String in OS.get_environment("VIEWS").split(";", false):
			if view == "own":                        # (what she who wears the lid sees herself)
				m.cams[maxi(0, b.wearer())].current = true
				for i in 3:
					await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s/own_%05d.jpg" % [stills, roundi(at * 100.0) + 1000], 0.9)
				cam.current = true
				continue
			var v := view.split_floats(",")
			cam.fov = v[6]
			cam.global_position = b.position + Vector3(v[0], v[1], v[2])
			cam.look_at(b.position + Vector3(v[3], v[4], v[5]))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/v%d_%05d.jpg" % [stills, k, roundi(at * 100.0) + 1000], 0.9)
			k += 1
		_busy = false
		get_viewport().disable_3d = true


func _cut(n: int, eye: Vector3, spot: Vector3, fov: float, dt: float, pull := 3.0) -> void:
	if _shot != n:
		_shot = n
		_eye = eye
		_spot = spot
		cam.fov = fov
		_say("shot %d" % n)
	var k := 1.0 - exp(-pull * dt)
	_eye = _eye.lerp(eye, k)
	_spot = _spot.lerp(spot, k)
	cam.fov = lerpf(cam.fov, fov, k)
	cam.global_position = _eye
	cam.look_at(_spot)
	cam.current = true


func _look(dt: float) -> void:
	var o: Vector3 = b.position
	var age := _age()
	var he := m.wizard(1).f.torso.global_position
	var she := m.wizard(0).f.torso.global_position
	var line: Vector3 = ((she if age < 0.0 else o + b.home_way()) - o).slide(Vector3.UP).normalized()
	var aside := Vector3.UP.cross(line)
	if aside.z < 0.0:
		aside = -aside
	if age < 0.0:
		_cut(0, o + line * 1.7 + aside * 5.6 + Vector3.UP * 1.5, o + line * 1.5 + Vector3.UP * 1.45, 50.0, dt)
	elif age < b.num("still_s") + 0.02:
		_cut(0, o + line * 0.7 + aside * 4.5 + Vector3.UP * 1.35, o + line * 0.75 + Vector3.UP * 1.55, 47.0, dt, 3.0)
	elif age < 3.3:
		_cut(0, o + line * 1.2 + aside * 5.6 + Vector3.UP * 1.5, o + line * 1.0 + Vector3.UP * 1.25, 50.0, dt, 7.0)
	else:
		_cut(1, he + aside * 2.6 + line * 0.25 + Vector3(0, 0.4, 0), he + line * 0.25 + Vector3.UP * 0.28, 46.0, dt, 2.0)
