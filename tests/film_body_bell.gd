extends Node
## A film of the bell rung by a thrown wizard (main.gd -- --probe film_body_bell). Not in the gate. TAKE=side (the one to
## show): two seats, seen from four and a half metres beside the throw, over half a second after the last thing has fallen.
## The other takes: four seats of a social Bell Market. The seats are driven by a script through the same buttons and mouse motion as a player: the throw is a drawn C, let
## go on the view of its caster; the bell, the flights and the answers are the game's own. Only the starting places, the
## camera and the hidden HUD are ours. TAKE = side | wide | bell | water | ward. STILLS + AT: only those moments, as PNG.

const Bells := preload("res://tests/bell_throw_kit.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const START_S := 5.0       # (after the party's first pulse, before the warning of the next)
const END_S := 10.7
const LONGEST_S := 10.5     # (side) from the first picture

var take := OS.get_environment("TAKE") if OS.get_environment("TAKE") != "" else "side"
var stills := OS.get_environment("STILLS")
var _due := Array(OS.get_environment("AT").split_floats(",", false))
var m: DuelMatch
var cam: Camera3D
var p: Dictionary
var pens: Array[BotHand] = []
var n := Vector3.ZERO
var s := Vector3.ZERO
var rang_at := INF
var _grip_at := INF
var _let_go := INF
var _plan := {}
var _eye := Vector3.INF
var _spot := Vector3.ZERO
var _told := ""
var seats := 4
var _busy := 0.0           # (side) the last moment something was still in the air or on its way down
var _was := {}


func _ready() -> void:
	process_priority = 1000
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.75
	get_viewport().disable_3d = true
	_run.call_deferred()


func _say(what: String) -> void:
	print("FILM %s t %.2f %s" % [take, m.clock, what])


func _run() -> void:
	seed(12)
	seats = 2 if take == "side" else 4
	var looks := []
	for q in seats:
		var look := LookData.random(90 + q)
		look.robe = ["storm", "wine", "forest", "oat"][q]
		look.trim = LookData.nearest_trim(look.robe, look.trim)
		looks.append(look)
	m = DuelMatch.start(self, {"mode": "bot", "foe": "bot", "training": seats > 2, "party": true, "players": seats, "arena": "bell_market", "seed": 12,
		"round_s": 45.0, "max_rounds": 1, "probe": true, "room_looks": looks, "headless": DisplayServer.get_name() == "headless"})
	for bot: DuelBot in m.training_bots:
		bot.set_physics_process(false)
	if is_instance_valid(m.bot):
		m.bot.set_physics_process(false)
	m._fight()
	for q in seats:
		var ci: CasterInput = m.inputs[q]
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
		pens.append(BotHand.new(700 + q))
	for layer in m.court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 48.0
	add_child(cam)
	p = Bells.bell(m)
	n = Bells.inward(p)
	s = n.cross(Vector3.UP) * (-1.0 if take == "side" else 1.0)     # (a duel's square has a wooden screen on the other side)
	m.clock = START_S - 1.2
	m.court.get_node("PartyRules")._last = 0        # (its first pulse is behind us)
	_place(0, n * 1.7 - s * 1.75)      # the thrower, well inside the ring
	_place(1, n * 3.3 - s * 0.1)       # his friend
	if take == "side":
		# The bell on the left, the flight across the picture, the thrower beyond it and well inside the ring.
		_place(0, n * 1.75 - s * 1.55)
		_place(1, n * 3.0)
		m.court.get_node("PartyRules").set_physics_process(false)   # (the arena's own pulse is not in this story,
		m.court.get_node("PartyView").queue_free()                  # nor the ring that gives warning of it)
	else:
		_place(2, n * 4.2 + s * 1.0)       # sees it coming
		_place(3, -n * 0.8 + s * 2.2)      # does not
	m.court.knock.pushed.connect(func(f: Fighter, i: Dictionary):
		if i.get("grip", false):
			_grip_at = m.clock
		elif f.slot == 1 and _grip_at < INF and _let_go == INF:
			_let_go = m.clock
		_say("push slot %d tier %d dv %.2f %s" % [f.slot, i.tier, i.dv, "grip" if i.get("grip", false) else ""]))
	m.court.knock.slammed.connect(func(f: Fighter, hit: Dictionary, who: int): _say("slot %d thrown by %d meets %s at %.2f m/s" % [f.slot, who, hit.wall.name, hit.speed]))
	_busy = START_S + 3.0
	while m.clock < (minf(_busy + 0.5, START_S + LONGEST_S) if take == "side" else END_S) and m.phase == "fight":
		_stir()
		for q in seats:
			_play(q)
		if p.state == 1 and rang_at == INF:
			rang_at = m.clock
			_say("BONG blow %s owner %d" % [p.blow, p.owner])
		var now := "state %d  heights %s states %s" % [p.state, m.court.wizards.map(func(w): return snappedf(w.f.torso.global_position.y, 0.01)), m.court.wizards.map(func(w): return w.f.state)]
		if Engine.get_physics_frames() % 24 == 0 and now != _told:
			_told = now
			_say(now)
		await get_tree().physics_frame
	_say("end, hazards %s" % [Bells.rows(m, "hazard").map(func(h): return [h.kind, h.victims])])
	get_tree().quit()


## Anything of theirs still falling: a body off the floor or getting up, a hat on its way.
func _stir() -> void:
	for w: Wizard in m.court.wizards:
		var up := w.f.state != "stand" or w.airborne()
		if is_instance_valid(w.hat) and is_instance_valid(w.hat.body_) and w.hat.body_.linear_velocity.length() > 0.25:
			up = true
		if up != bool(_was.get(w.slot, false)):
			_was[w.slot] = up
			_say("slot %d %s" % [w.slot, "up in the air or on the floor" if up else "stands, his hat lies"])
		if up:
			_busy = m.clock
	if m.court.relics.props.any(func(q): return q.state == 1):
		_busy = m.clock
	for q: Dictionary in m.court.relics.props:
		if q.kind == "bell" and q.view != null and is_instance_valid(q.view._wreck) and q.view._wreck.pieces.values().any(func(b): return b.linear_velocity.length() > 0.4):
			_busy = m.clock


func _place(q: int, off: Vector3) -> void:
	m.wizard(q).f.teleport(p.foot + off, true)
	if is_instance_valid(m.wizard(q).hat):
		m.wizard(q).hat._seen = false      # (being set down here is no jolt: it stays on)
	var cam_: MagisterCam = m.cams[q]
	cam_.yaw = Bells.yaw_to(p.foot + off, p.foot)
	cam_.pitch = 0.0


## Draws once; true while the pen or the charged orb is busy.
func _draw(q: int, glyph: String, at_s: float) -> bool:
	var ci: CasterInput = m.inputs[q]
	if not _plan.has(q) and m.clock >= at_s:
		m.casters[q].pool.mana = Tuning.f("mana.max")
		if pens[q].start(ci, {"symbols": [glyph], "ending": "bolt", "size": 0.37, "noise": 0.2, "charge_s": 0.0, "speed": 1.7, "feint": false, "echo": false},
				get_viewport().get_visible_rect().size, 0.0):
			_plan[q] = "draw"
			_say("slot %d draws %s" % [q, glyph])
	if _plan.get(q, "") == "draw":
		var what := pens[q].advance(ci)
		if what != "":
			_plan[q] = "aim"
			_say("slot %d %s, charged %s" % [q, what, ci.charged()])
	return _plan.get(q, "") == "draw"


## The mouse turns to `at` at a human pace; true when it is there.
func _turn(q: int, at: Vector3, deg_s := 420.0) -> bool:
	return BotAim.turn(m.inputs[q], at, Vector2.ZERO, deg_s, 1.0 / Engine.physics_ticks_per_second)


func _fire(q: int) -> void:
	var ci: CasterInput = m.inputs[q]
	if not ci.charged() or _plan.get(q, "") != "aim":
		return
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	_plan[q] = "fired"
	_say("slot %d fires" % q)


func _play(q: int) -> void:
	var ci: CasterInput = m.inputs[q]
	var me := m.wizard(q).f
	if not me.alive:
		return
	var rung := rang_at < INF
	match q:
		0:
			if _draw(q, "C", START_S + 0.25):
				return
			if _plan.get(q, "") == "aim":
				if _turn(q, m.wizard(1).f.torso.global_position) and m.clock > START_S + 1.2:
					_fire(q)
			elif _grip_at < INF and not rung:
				# The throw goes the way he looks, so he swings his view along his friend's line to the bell.
				var way: Vector3 = (p.foot - m.wizard(1).f.torso.global_position).slide(Vector3.UP).normalized()
				_turn(q, ci.cam.global_position + way * 9.0 + Vector3.DOWN * 0.4)
			elif rung and take == "side" and p.state == 1:
				# (Pleased with himself, he comes nearer to look at the face in the bronze.)
				_turn(q, p.foot + n * 0.4 + Vector3.UP * 1.3, 300.0)
				var way: Vector3 = (p.foot + n * 0.75 - s * 1.15 - me.torso.global_position).slide(Vector3.UP)
				ci.move_axis = Vector2(way.normalized().dot(ci.cam.flat_right()), way.normalized().dot(ci.cam.flat_forward())) * 0.8 \
						if m.clock > rang_at + 0.3 and way.length() > 0.2 else Vector2.ZERO
			elif rung and take == "side" and p.state == 2:
				ci.move_axis = Vector2.ZERO
				if m.clock > rang_at + 2.1:
					_turn(q, m.wizard(1).f.torso.global_position, 260.0)
			elif rung:
				_turn(q, p.foot + Vector3.UP * 1.2, 300.0)
				if take == "ward" and m.clock > rang_at + 0.35 and not _plan.has("ward"):
					_plan["ward"] = true
					ci.press(1 - ci.wand_hand())
					_say("slot 0 raises his Ward")
		1:
			# Up again, he feels for his hat (the game's own key), and looks round for it.
			if take == "side" and me.state == "stand" and p.state == 2:
				if not _plan.has("hat"):
					if _turn(q, p.foot + n * 4.2 + s * 1.6 + Vector3.UP * 1.1, 200.0):
						_plan["hat"] = m.clock
						ci.hat_pressed.emit()
						_say("slot 1 feels for his hat")
				elif m.wizard(1).f.has_meta(&"ord_hat_hand"):
					_busy = m.clock
		2:
			if take == "water":
				if _grip_at < INF and _draw(q, "wave", _grip_at + 0.05):
					return
				if _turn(q, p.foot + Vector3.UP * 0.95) and rung and m.clock > rang_at + 0.45:
					_fire(q)
			elif rung and m.clock > rang_at + 0.18:
				_run_off(q, (n + s * 0.25).normalized(), rang_at + 0.62)
		3:
			if rung and m.clock > rang_at + (0.95 if take != "water" else 0.3) and p.state != 0:
				_run_off(q, (s - n * 0.1).normalized(), INF)
			elif p.state == 0:
				ci.move_axis = Vector2.ZERO


func _run_off(q: int, way: Vector3, dash_at: float) -> void:
	var ci: CasterInput = m.inputs[q]
	_turn(q, m.wizard(q).f.torso.global_position + way * 8.0, 700.0)
	var there := m.wizard(q).f.torso.global_position.distance_to(p.foot) > 6.6
	ci.move_axis = Vector2.ZERO if there else Vector2(way.dot(ci.cam.flat_right()), way.dot(ci.cam.flat_forward()))
	if m.clock >= dash_at and not _plan.has("dash%d" % q):
		_plan["dash%d" % q] = true
		ci.dodge()


func _process(dt: float) -> void:
	if cam == null or p.is_empty() or m.clock < START_S - 0.4:
		return
	_look(dt)
	for c: MagisterCam in m.cams:
		c._ui.visible = false
	if stills == "":
		if m.clock >= START_S and get_viewport().disable_3d:
			get_viewport().disable_3d = false
			_say("from frame %d" % Engine.get_frames_drawn())
	elif not _due.is_empty() and m.clock >= float(_due[0]):
		var at := float(_due.pop_front())
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%04d.png" % [stills, take, roundi(at * 100.0)])
		get_viewport().disable_3d = true


func _look(dt: float) -> void:
	var foot: Vector3 = p.foot
	var quick := 3.0
	var eye := foot + n * 1.7 + s * 7.7 + Vector3.UP * 2.3
	var spot := foot + n * 1.2 + Vector3.UP * 1.3
	if take == "side":
		eye = foot + n * 1.45 + s * 4.7 + Vector3.UP * 1.5
		spot = foot + n * 1.15 + Vector3.UP * 1.12
		if rang_at == INF:
			cam.fov = 41.0
		if _let_go < INF:
			# Nearer for the blow, and round to the side he hits: his head, the bronze and what stays in it.
			quick = 5.0
			eye = foot + n * 3.3 + s * 2.5 + Vector3.UP * 1.45
			spot = foot + n * 0.8 + Vector3.UP * 1.0
		var burst := rang_at + Tuning.f("relics.guard_s")
		if m.clock > rang_at + 0.75 and m.clock < burst + 1.7:
			# Back and up: both of them and the bell in the picture until the thrower is down again.
			quick = 5.0
			# (Low, so that who leaves the floor is seen to leave it.)
			eye = foot + n * 3.5 + s * 3.6 + Vector3.UP * 1.0
			spot = foot + n * 1.0 - s * 0.4 + Vector3.UP * 1.3
			cam.fov = lerpf(cam.fov, 50.0, 1.0 - exp(-5.0 * dt))
		elif m.clock >= burst + 1.7:
			quick = 2.5
			eye = foot + n * 2.8 + s * 3.2 + Vector3.UP * 1.45
			spot = foot + n * 1.45 + Vector3.UP * 1.05
			cam.fov = lerpf(cam.fov, 41.0, 1.0 - exp(-2.5 * dt))
	if take == "bell":
		# The same seconds from the middle of the square, low: whoever flies crosses the sky.
		eye = foot + n * 6.6 - s * 1.3 + Vector3.UP * 1.0
		spot = foot + n * 0.3 - s * 0.1 + Vector3.UP * 1.5
	if not _eye.is_finite():
		_eye = eye
		_spot = spot
	var pull := 1.0 - exp(-quick * dt)
	_eye = _eye.lerp(eye, pull)
	_spot = _spot.lerp(spot, pull)
	cam.global_position = _eye
	cam.look_at(_spot)
	cam.current = true
