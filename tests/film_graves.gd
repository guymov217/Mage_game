extends Node
## Films of the graveyard's tombs (main.gd -- --probe film_graves). Not in the gate. SCENE=tombs: three of them one after the
## other, a skeleton, a dead wizard, nothing. SCENE=angel: the stone angel, then a tomb with a skeleton. Two seats of a social
## room, driven through the same buttons and mouse as a player: each throw is a drawn C, let go on the view of its caster; what
## breaks, falls and is found in there is the game's own. Ours: the places they start from, what is dealt into the tombs that
## are filmed, the camera, the hidden HUD.
## ONLY=<shot number>. STILLS=<dir> with EVERY=<s>: PNGs instead of a movie. It prints the movie's frame of every blow.
const Goods := preload("res://scripts/ordan/maps/things/grave_goods.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")

var stills := OS.get_environment("STILLS")
var every := float(OS.get_environment("EVERY")) if OS.get_environment("EVERY") != "" else 0.25
var scene := OS.get_environment("SCENE") if OS.get_environment("SCENE") != "" else "tombs"
var m: DuelMatch
var cam: Camera3D
var pens: Array[BotHand] = []
var shots := []
var shot := {}
var t: Node3D = null            # the tomb of this shot
var d := Vector3.ZERO           # the way he is thrown
var s := Vector3.ZERO           # the camera's side
var state := ""                 # draw, aim, fired, gripped, thrown, struck
var blow_at := INF
var _eye := Vector3.INF
var _spot := Vector3.ZERO
var _next := 0.0
var _n := 0
var _has := ""
var _cut := 0


func _ready() -> void:
	process_priority = 1000
	get_viewport().scaling_3d_scale = float(OS.get_environment("SCALE3D")) if OS.get_environment("SCALE3D") != "" else 0.75
	get_viewport().disable_3d = true
	_run.call_deferred()


func _run() -> void:
	seed(12)
	# thing: 0 the angel, 1.. the tombs, in the order the map places them. side: of the flight, the camera's. from: he to it.
	shots = [{"thing": 1, "in": Goods.BONES, "by": 0, "side": -1.0, "from": 2.5, "for": 5.4}, {"thing": 4, "in": Goods.BODY, "by": 1, "side": 1.0, "from": 2.5, "for": 4.0},
		{"thing": 6, "in": Goods.EMPTY, "by": 1, "side": 1.0, "cam": -1.0, "from": 2.5, "for": 5.4}]
	if scene == "angel":
		shots = [{"thing": 0, "in": Goods.BONES, "by": 0, "side": 1.0, "from": 2.7, "aside": 0.3, "for": 7.5}, {"thing": 1, "in": Goods.BONES, "by": 1, "side": -1.0, "from": 2.5, "for": 4.9}]
	var fill := []
	fill.resize(40)
	fill.fill(Goods.EMPTY)
	for q: Dictionary in shots:
		fill[q.thing] = q.in
	Goods.force = fill
	if OS.get_environment("ONLY") != "":
		shots = Array(OS.get_environment("ONLY").split(",")).map(func(x): return shots[int(x)])
	var looks := []
	for q in 2:
		var look := LookData.random(90 + q)
		look.robe = ["storm", "wine"][q]
		look.trim = LookData.nearest_trim(look.robe, look.trim)
		looks.append(look)
	var at := Time.get_ticks_msec()
	m = DuelMatch.start(self, {"mode": "bot", "foe": "bot", "party": true, "players": 2, "arena": "graveyard", "seed": 12,
		"round_s": 120.0, "final_test_at_s": 119.0, "max_rounds": 1, "probe": true, "room_looks": looks, "headless": DisplayServer.get_name() == "headless"})
	_say("the court was built in %d ms; tombs %s" % [Time.get_ticks_msec() - at, m.court.things.things.map(func(x): return [x.kind, x.position, snappedf(x.rotation.y, 0.01)])])
	if is_instance_valid(m.bot):
		m.bot.set_physics_process(false)
	m._fight()
	for q in 2:
		var ci: CasterInput = m.inputs[q]
		ci.human = false
		ci.frame_clock = true
		ci.cam.frame_clock = true
		pens.append(BotHand.new(700 + q))
		var cs: Caster = m.casters[q]
		cs.cast.connect(func(ev): _say("cast by %d: %s" % [q, [ev.spec.subject, ev.spec.payload, ev.spec.form, ev.spec.polarity, ev.spec.backfire, ev.spec.power]]))
		cs.fizzled.connect(func(_a, _b, why): _say("fizzled by %d: %s" % [q, why]))
		cs.charge_ended.connect(func(_ev, how): _say("charge of %d: %s" % [q, how]))
		cs.refused.connect(func(_ev): _say("refused by %d" % q))
	for layer in m.court.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	m.court.get_node("PartyRules").set_physics_process(false)
	# (The arena's own pulse and its spring are not in this film.)
	m.court.get_node("PartyView").set_process(false)
	m.court.get_node("PartyGlints").visible = false
	m.court.get_node("RinseSprings").visible = false
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 44.0
	add_child(cam)
	m.court.knock.pushed.connect(func(f: Fighter, i: Dictionary):
		if i.get("grip", false):
			state = "gripped"
			_show(true)
		elif state == "gripped":
			state = "thrown"
		_say("push slot %d tier %d dv %.2f %s" % [f.slot, i.tier, i.dv, "grip" if i.get("grip", false) else ""]))
	for i in shots.size():
		await _shoot(shots[i])
	_say("end")
	get_tree().quit()


func _say(what: String) -> void:
	print("FILM %s t %.2f frame %d %s" % [scene, m.clock if is_instance_valid(m) else 0.0, Engine.get_frames_drawn(), what])


func _show(on: bool) -> void:
	if stills == "":
		get_viewport().disable_3d = not on


func _shoot(q: Dictionary) -> void:
	_show(false)
	shot = q
	t = m.court.things.things[q.thing]
	var mid := (m.court.to_global(Vector3.ZERO) - t.global_position).slide(Vector3.UP)
	# Through its face, from the side of the open middle.
	d = -t.global_basis.z.slide(Vector3.UP).normalized() * signf(t.global_basis.z.dot(mid))
	s = d.cross(Vector3.UP) * float(q.side)
	var she: int = q.by
	var he := 1 - she
	state = ""
	blow_at = INF
	_cut = 0
	_eye = Vector3.INF
	_place(he, t.global_position - d * float(q.from), t.global_position)
	_place(she, t.global_position - d * (float(q.from) + 1.7) - s * float(q.get("aside", 1.1)), m.wizard(he).f.torso.global_position)
	s *= float(q.get("cam", 1.0))      # (the camera may stand on the other side of his flight)
	for i in 50:
		await get_tree().physics_frame
	var t0 := m.clock
	m.casters[she].pool.mana = Tuning.f("mana.max")
	_draw_c(she)
	var t1 := t0
	while m.clock < minf(blow_at + float(q.for), t0 + 14.0) and m.phase == "fight":
		_play(she, he)
		if state in ["draw", "aim", "fired"] and m.clock > t1 + 3.5:      # (it did not come: once more)
			_say("again")
			t1 = m.clock
			m.casters[she].pool.mana = Tuning.f("mana.max")
			_draw_c(she)
		if blow_at == INF and t.state == 2:
			blow_at = m.court.things.started(t)
			_say("BLOW thing %d %s by slot %d at %.2f m/s, inside %d" % [q.thing, t.kind, t.seat, t.blow.length(), m.court.things.goods.deal[t]])
		var has: String = m.court.things.goods.kept(m.wizard(he).f)
		if has != _has:
			_has = has
			_say("he has: %s" % has)
		await get_tree().physics_frame
	_say("shot over: he %s, his hand came within %.2f m, stood after %s" % [m.wizard(he).f.state, t._feel if t.kind == "tomb_angel" else -1.0, m.court.things.spans.map(func(r): return snappedf(r.s, 0.01))])


func _draw_c(she: int) -> void:
	pens[she].start(m.inputs[she], {"symbols": ["C"], "ending": "bolt", "size": 0.37, "noise": 0.2, "charge_s": 0.0, "speed": 1.7, "feint": false, "echo": false},
		get_viewport().get_visible_rect().size, 0.0)
	state = "draw"


func _place(q: int, at: Vector3, to: Vector3) -> void:
	m.wizard(q).f.teleport(Vector3(at.x, 0.0, at.z), true)
	if is_instance_valid(m.wizard(q).hat):
		m.wizard(q).hat._seen = false
	m.cams[q].yaw = Bells.yaw_to(at, to)
	m.cams[q].pitch = 0.0


func _turn(q: int, at: Vector3, deg_s := 420.0) -> bool:
	return BotAim.turn(m.inputs[q], at, Vector2.ZERO, deg_s, 1.0 / Engine.physics_ticks_per_second)


func _play(she: int, he: int) -> void:
	var ci: CasterInput = m.inputs[she]
	match state:
		"draw":
			if pens[she].advance(ci) != "":
				state = "aim"
		"aim":
			if _turn(she, m.wizard(he).f.torso.global_position) and ci.charged():
				ci.press(ci.wand_hand())
				ci.unpress(ci.wand_hand())
				state = "fired"
		"gripped", "thrown":
			var way := (t.global_position - m.wizard(he).f.torso.global_position).slide(Vector3.UP).normalized()
			_turn(she, ci.cam.global_position + way * 9.0 + Vector3.DOWN * float(shot.get("dip", 0.4)))
	if scene == "angel" and t.kind == "tomb_angel" and blow_at < INF:
		var age := m.clock - blow_at
		ci.move_axis = Vector2.ZERO
		var far := (m.wizard(she).f.torso.global_position - t.global_position).dot(-d)
		if age > 0.75 and age < 1.9 and far < 5.5:      # she sees it coming and backs away: its head comes down before her toes
			ci.move_axis = Vector2((-d).dot(ci.cam.flat_right()), (-d).dot(ci.cam.flat_forward()))
		elif age > 2.0:
			_turn(she, t.global_position + Vector3.UP * 0.8, 240.0)


func _process(dt: float) -> void:
	if cam == null or t == null:
		return
	_look(dt)
	for c: MagisterCam in m.cams:
		c._ui.visible = false
	if stills != "" and state in ["gripped", "thrown"] and m.clock >= _next:
		_next = m.clock + every
		var name_ := "%s/%s_%d_%02d_%s.png" % [stills, scene, shot.thing, _n, "%+.2f" % (m.clock - blow_at) if blow_at < INF else "before"]
		_n += 1
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg(name_.replace(".png", ".jpg"), 0.85)
		get_viewport().disable_3d = true


func _look(dt: float) -> void:
	var foot := t.global_position
	var age := m.clock - blow_at if blow_at < INF else -1.0
	var quick := 3.0
	var eye := foot - d * 1.0 + s * 4.3 + Vector3.UP * 1.45
	var spot := foot - d * 0.45 + Vector3.UP * 0.95
	if t.kind == "grave" and age > (0.9 if int(shot["in"]) != Goods.BODY else 0.4):
		# Nearer to where he lies and gets up.
		var him := Knockback.com(m.wizard(1 - int(shot.by)).f)
		spot = Vector3(him.x, 0.85, him.z)
		eye = spot + s * 2.9 - d * 0.9 + Vector3.UP * 0.55
		if int(shot["in"]) == Goods.BODY and age < 1.7:
			quick = 5.0
			spot = m.wizard(1 - int(shot.by)).f.head.global_position + Vector3.UP * 0.1
			eye = spot + s * 2.9 - d * 0.5 + Vector3.UP * 0.75
		if int(shot["in"]) == Goods.EMPTY:      # (down into the niche: nobody in it)
			quick = 4.0
			spot = foot + d * 0.2 + Vector3.UP * lerpf(0.45, 0.85, smoothstep(1.7, 2.3, age))
			eye = foot - d * 0.7 + s * 2.2 + Vector3.UP * 1.6
		if age > 2.5:
			spot.y = 1.2 if int(shot["in"]) != Goods.EMPTY else 1.3
			eye = spot + s * (3.3 if int(shot["in"]) != Goods.EMPTY else 2.7) - d * 0.9 + Vector3.UP * 0.35
			if int(shot["in"]) == Goods.BODY:      # (and to the dead one beside him)
				spot.y = 0.9
				eye = spot + s * 4.0 - d * 0.9 + Vector3.UP * 0.75
			if int(shot["in"]) == Goods.EMPTY and m.wizard(1 - int(shot.by)).f.state == "stand":      # (and to who sits on her head)
				quick = 4.5
				spot = m.wizard(1 - int(shot.by)).f.head.global_position + Vector3.UP * 0.06
				eye = spot + s * 1.5 + d * 0.75 + Vector3.UP * 0.25
	if t.kind == "tomb_angel":
		# From the side: him in the hole, the angel's way down and her at the end of it, in one picture.
		var low := smoothstep(0.9, 1.7, age)
		eye = foot - d * 5.0 + s * 3.95 + Vector3.UP * 1.9
		spot = foot - d * lerpf(2.5, 3.1, low) + Vector3.UP * lerpf(1.9, 0.95, low)
		if age > 2.15:
			# (A cut.) The stone face, and the hand out of the hole that finds it.
			quick = 1.0
			# (From before the hole and above: no post of the tomb between, and both faces, his and the stone one.)
			eye = foot - d * 2.5 + s * 0.5 + Vector3.UP * 1.9
			spot = foot - d * 1.05 + Vector3.UP * 0.78
			if _cut == 0:
				_cut = 1
				_eye = eye
				_spot = spot
		if age > 3.1:
			# (A cut: he is seen from before, the fallen angel behind him.)
			eye = foot + d * 1.45 + s * 1.85 + Vector3.UP * 1.95
			spot = foot - d * 0.25 + Vector3.UP * 1.35
			if _cut == 1:
				_cut = 2
				_eye = eye
				_spot = spot
	if not _eye.is_finite():
		_eye = eye
		_spot = spot
	var pull := 1.0 - exp(-quick * dt)
	_eye = _eye.lerp(eye, pull)
	_spot = _spot.lerp(spot, pull)
	cam.global_position = _eye
	cam.look_at(_spot)
	cam.fov = (56.0 if age < 2.15 else 44.0) if t.kind == "tomb_angel" else 44.0
	cam.current = true
