extends Node
## A film of the copper boiler (main.gd -- --probe film_boiler). Not in the gate. A social alchemy hall for two, the seats driven by
## a script through the same buttons and mouse motion as a player: the throw is a drawn C, let go on the view of its caster; the
## boiler, the flights, who is thrown and whose head the lid finds are the game's own. Only the starting places, the camera and
## the hidden HUD are ours. STILLS=folder AT=ages after the touch (s): only those moments, as pictures.
## VIEWS="x,y,z,x,y,z,fov;..." (eye and spot from the boiler's foot): each of them from these besides the film's own camera.
const Bells := preload("res://tests/bell_throw_kit.gd")
const START_S := 5.0
const FROM := 0.12         # where he flies from, round the boiler (rad, 0: the open floor behind it)
const HER := Vector3(1.55, 0, 3.75)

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
	m = DuelMatch.start(self, {"mode": "bot", "foe": "bot", "training": true, "party": true, "players": 2, "arena": "alchemy_lab", "seed": 12,
		"round_s": 45.0, "max_rounds": 1, "probe": true, "room_looks": looks, "headless": DisplayServer.get_name() == "headless"})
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
	_place(0, HER, Vector3.ZERO)                                    # she throws
	_place(1, _round(FROM, 2.75), HER)                              # him
	m.court.knock.pushed.connect(func(f: Fighter, i: Dictionary):
		if i.get("grip", false):
			_grip_at = minf(_grip_at, m.clock)
		_say("push slot %d tier %d dv %.2f %s" % [f.slot, i.tier, i.dv, "grip" if i.get("grip", false) else ""]))
	while m.phase == "fight" and m.clock < 40.0:
		if _touch == INF and b.state == 2:
			_touch = m.clock
			_say("TOUCH row %s, roll %s, side %s, he is at %s" % [m.court.things.capture(), b.roll(), b.side(), Knockback.com(m.wizard(1).f)])
		if _touch == INF and m.clock > START_S + 7.0 or _age() > 11.6:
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


## He walks to `to` (round the boiler), and stands when he is there.
func _walk(q: int, to: Vector3, face: Vector3) -> void:
	var ci: CasterInput = m.inputs[q]
	var way: Vector3 = (b.position + to - m.wizard(q).f.torso.global_position).slide(Vector3.UP)
	ci.move_axis = Vector2.ZERO
	if way.length() > 0.25:
		way = way.normalized()
		ci.move_axis = Vector2(way.dot(ci.cam.flat_right()), way.dot(ci.cam.flat_forward()))
	_turn(q, face, 300.0)


func _play(q: int) -> void:
	var ci: CasterInput = m.inputs[q]
	var me := m.wizard(q).f
	var age := _age()
	if not me.alive:
		return
	var top: Vector3 = b.position + Vector3.UP * (1.9 if age < 2.9 else 9.0)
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
		elif age > 0.5 and age < 6.4:
			_turn(q, top, 200.0)
		elif age > 6.55:
			_turn(q, me.torso.global_position + Vector3(0.75, 0.1, 6.0), 190.0)      # (that is that)
	elif me.state == "stand" and age > 3.3 and age < 6.2:
		_walk(q, b.landing() + Vector3(-0.6, 0, 0.0), top)                          # (where did it go?)
	else:
		ci.move_axis = Vector2.ZERO
		if age > 2.0 and age < 3.3:
			_turn(q, top, 260.0)


func _process(dt: float) -> void:
	if cam == null or b == null or m.clock < START_S - 0.4:
		return
	_look(dt)
	for c: MagisterCam in m.cams:
		c._ui.visible = false
	if stills == "":
		if _grip_at < INF and get_viewport().disable_3d:
			get_viewport().disable_3d = false
			_say("from frame %d" % Engine.get_frames_drawn())
	elif not _due.is_empty() and (_age() >= float(_due[0]) and _touch < INF or (float(_due[0]) < 0.0 and _grip_at < INF)):
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/b_%05d.jpg" % [stills, roundi(at * 100.0) + 1000], 0.9)
		var k := 0
		for view: String in OS.get_environment("VIEWS").split(";", false):
			var v := view.split_floats(",")
			cam.fov = v[6]
			cam.global_position = b.position + Vector3(v[0], v[1], v[2])
			cam.look_at(b.position + Vector3(v[3], v[4], v[5]))
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/v%d_%05d.jpg" % [stills, k, roundi(at * 100.0) + 1000], 0.9)
			k += 1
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
	if age < 0.0:
		_cut(0, o + Vector3(-2.3, 1.5, 5.3), o + Vector3(0.5, 1.2, 1.4), 49.0, dt)
	elif age < 1.0:
		_cut(0, o + Vector3(-1.0, 1.45, 4.3), o + Vector3(0.1, 1.2, 0.3), 46.0, dt, 5.0)
	elif age < 2.62:
		# What he left there, the needle, and the two of them.
		_cut(0, o + Vector3(-1.3, 1.65, 5.9), o + Vector3(0.6, 1.2, 1.0), 49.0, dt, 2.4)
	elif age < 4.85:
		# The camera goes up with it, as far as it can.
		var up: float = clampf(b.pot(age).origin.y, 0.0, 14.0)
		_cut(1, o + Vector3(-3.3, 1.0, 5.6), o + Vector3(0.2, 1.5 + up * 0.37, 0), lerpf(58.0, 76.0, clampf(up / 8.0, 0.0, 1.0)), dt, 9.0)
	elif age < 5.75:
		# From above, as the hole sees them.
		_cut(2, o + Vector3(-2.9, 3.3, 0.3), o + Vector3(-0.1, 1.0, 1.55), 50.0, dt, 1.0)
	elif age < 7.3:
		_cut(3, o + Vector3(-0.9, 1.35, 6.6), o + Vector3(-0.05, 1.35, 1.2), 52.0, dt)
	else:
		var head: Vector3 = m.wizard(maxi(0, b.wearer())).f.torso.global_position
		_cut(4, head + Vector3(0.55, 0.65, 3.0), head + Vector3(-0.2, 0.62, 0), 46.0, dt, 2.0)
