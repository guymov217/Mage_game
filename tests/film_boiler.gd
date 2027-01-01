extends Node
## A film of the copper boiler (main.gd -- --probe film_boiler). Not in the gate. A social alchemy hall for two, the seats driven by
## a script through the same buttons and mouse motion as a player: the throw is a drawn C, let go on the view of its caster; the
## boiler, the flights, who is thrown and whose head the lid finds are the game's own. Only the starting places, the camera and
## the hidden HUD are ours. STILLS=folder AT=ages after the touch (s): only those moments, as pictures.
## HALL=seats TURN=radians: another hall, the two of them and where he comes from turned that far round the boiler (for pictures).
## VIEWS="x,y,z,x,y,z,fov;..." (eye and spot from the boiler's foot): each of them from these besides the film's own camera.
const Bells := preload("res://tests/bell_throw_kit.gd")
const START_S := 5.0
var FROM := 0.12 + float(OS.get_environment("TURN"))         # where he flies from, round the boiler (rad, 0: the open floor behind it)
var HER := Vector3(1.55, 0, 3.75).rotated(Vector3.UP, float(OS.get_environment("TURN")))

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
	m = DuelMatch.start(self, {"mode": "bot", "foe": "bot", "training": true, "party": true, "players": maxi(2, int(OS.get_environment("HALL"))), "arena": "alchemy_lab", "seed": 12,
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
	_place(1, _round(FROM, 2.75), HER)                              # him
	m.court.knock.pushed.connect(func(f: Fighter, i: Dictionary):
		if i.get("grip", false):
			_grip_at = minf(_grip_at, m.clock)
		_say("push slot %d tier %d dv %.2f %s" % [f.slot, i.tier, i.dv, "grip" if i.get("grip", false) else ""]))
	while m.phase == "fight" and m.clock < 40.0:
		if _touch == INF and b.state == 2:
			_touch = m.clock
			_say("TOUCH row %s, roll %s, side %s, he is at %s" % [m.court.things.capture(), b.roll(), b.side(), Knockback.com(m.wizard(1).f)])
		if _touch == INF and m.clock > START_S + 7.0 or _age() > 10.2:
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


## He walks to `to` (round the boiler) at `pace`, his eyes on `face`, and stands when he is there.
func _walk(q: int, to: Vector3, face: Vector3, near := 0.22) -> void:
	var ci: CasterInput = m.inputs[q]
	var way: Vector3 = (b.position + to - m.wizard(q).f.torso.global_position).slide(Vector3.UP)
	ci.move_axis = Vector2.ZERO
	if way.length() > near:
		way = way.normalized()
		ci.move_axis = Vector2(way.dot(ci.cam.flat_right()), way.dot(ci.cam.flat_forward()))
	_turn(q, face, 300.0)


func _play(q: int) -> void:
	var ci: CasterInput = m.inputs[q]
	var me := m.wizard(q).f
	var age := _age()
	if not me.alive:
		return
	var go: float = b.num("launch_s")
	var land: float = b.num("land_s")
	var top: Vector3 = b.position + Vector3.UP * (1.7 if age < go else 9.0)
	if q == 0 and OS.get_environment("HALL") != "" and age < 0.0:       # (pictures only: thrown by hand)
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
		elif age > 2.35 and age < go + 0.3:
			_walk(q, HER + Vector3(0.45, 0, 1.0), top)                              # (that needle: back, slowly)
		elif age > 0.5 and age < land + 0.1:
			_walk(q, HER + Vector3(0.45, 0, 1.0), top, 0.6)
		elif age > land + 0.35:
			ci.move_axis = Vector2.ZERO
			_turn(q, me.torso.global_position + Vector3(0.75, 0.1, 6.0), 190.0)      # (that is that)
		return
	ci.move_axis = Vector2.ZERO
	if age > 0.72 and age < 0.78:
		ci.jump()                                                                   # (off the copper)
	elif me.state != "stand":
		return
	elif age < go + 0.25:
		_walk(q, _round(-0.15, 3.1), top)                                            # (he has seen it too)
	elif age < land - 1.1:
		_walk(q, _under(), b.to_global(_under()) + Vector3(0.3, 1.2, 5.0) if age > land - 2.1 else top)      # (where did it go?)
	elif age < land - 0.55:
		_turn(q, b.to_global(b.landing()) + Vector3(0.3, 0.0, 1.3), 420.0)          # (what is that on the floor?)
	else:
		_turn(q, b.to_global(_under()) + Vector3(0.3, 3.5, 4.0), 300.0)


## Where he stands when it comes back.
func _under() -> Vector3:
	return b.landing() + Vector3(-0.8, 0, 0.35)


func _process(dt: float) -> void:
	if cam == null or b == null or m.clock < START_S - 0.4:
		return
	if not _busy:
		_look(dt)
	for c: MagisterCam in m.cams:
		c._ui.visible = false
	if stills == "":
		if _grip_at < INF and get_viewport().disable_3d:
			get_viewport().disable_3d = false
			_say("from frame %d" % Engine.get_frames_drawn())
	elif not _busy and not _due.is_empty() and (_age() >= float(_due[0]) and _touch < INF or (float(_due[0]) < 0.0 and _grip_at < INF)):
		var at := float(_due.pop_front())
		_busy = true
		if OS.get_environment("NEAR") != "":
			for n: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
				var g := n as GeometryInstance3D
				var box: AABB = g.global_transform * g.get_aabb()
				if g.is_visible_in_tree() and box.size.length() < 3.0 and box.grow(0.05).intersects(AABB(b.position + Vector3(-0.1, 0.8, 0.9), Vector3(0.5, 0.5, 0.5))) and not m.wizard(1).is_ancestor_of(g):
					_say("near %s %s %s" % [str(g.get_path()).right(110), box, g.get_class()])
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
	var go: float = b.num("launch_s")
	var land: float = b.num("land_s")
	if age < 0.0:
		_cut(0, o + Vector3(-2.3, 1.5, 5.3), o + Vector3(0.5, 1.2, 1.4), 49.0, dt)
	elif age < 1.95:
		# He is in it; he comes off it; what he leaves there.
		if age < 1.0:
			_cut(0, o + b.side() * 4.0 + Vector3(-0.35, 1.45, 0), o + Vector3(0, 1.1, 0), 40.0, dt, 6.0)
		else:
			_cut(0, o + b.side() * 3.7 + Vector3(-1.0, 2.15, 0), o + Vector3(0, 1.05, 0), 40.0, dt, 3.0)      # (over his back)
	elif age < 2.5:
		# The needle.
		var dial: Transform3D = b.view._dials[_dial()][0].global_transform
		_cut(1, dial * Vector3(-0.25, 0.10, 1.5), dial * Vector3(0.0, -0.04, 0), 34.0, dt, 1.2)
	elif age < go + 0.12:
		# The two of them, as it sees them: past its side, clear of its steam.
		_cut(2, o + Vector3(-0.95, 1.75, 0.95), o + Vector3(0.62, 1.22, 3.95), 43.0, dt, 1.0)
	elif age < b.view.through_s() + 0.45:
		# The camera goes up with it, as far as it can.
		var up: float = clampf(b.pot(age).origin.y, 0.0, 14.0)
		_cut(3, o + Vector3(-3.4, 1.0, 6.1), o + Vector3(0.45, 1.5 + up * 0.37, 0), lerpf(58.0, 76.0, clampf(up / 8.0, 0.0, 1.0)), dt, 9.0)
	elif age < land + 1.15:
		# He under it, the spot on the floor; and where he goes.
		var at: Vector3 = b.to_global(b.landing())
		var he := m.wizard(1).f.torso.global_position
		if age < land:
			_cut(4, at + Vector3(-0.9, 2.5, 4.3), at + Vector3(-0.25, 0.75, 0.0), 44.0, dt, 1.0)
		else:
			var v := m.wizard(1).f.torso.linear_velocity.slide(Vector3.UP)
			_cut(4, at + Vector3(-1.5, 1.8, 4.5), he + v * 0.12 + Vector3(0.35, 0.1, 0), 42.0, dt, 14.0)
	else:
		var head: Vector3 = m.wizard(maxi(0, b.wearer())).f.torso.global_position
		_cut(5, head + Vector3(0.55, 0.65, 3.0), head + Vector3(-0.2, 0.62, 0), 46.0, dt, 2.0)


## The dial that looks towards the camera's side of the hall.
func _dial() -> int:
	var best := 0
	for k in 3:
		if (b.view._dials[k][0].global_basis.z as Vector3).dot(Vector3(-0.5, 0, 1.0)) > (b.view._dials[best][0].global_basis.z as Vector3).dot(Vector3(-0.5, 0, 1.0)):
			best = k
	return best
