extends "res://tests/pair_duel_kit.gd"
## The seven pairs the reviewers gave full marks, seen by a bystander close beside the victim (main.gd -- --probe film_seven; not a suite).
##   TAKE=hood|turncoat|shell|freefall|balloon|sling|sunmote   |   SEED=.. FORM=.. ME=x,z HIM=x,z   |   EYE=side,ahead,up FOV=..
##   TAKE=map ARENA=..   where every breakable stands, and the court from above
## An ordinary friends' duel (no School Lab): every spell is drawn with the hand, read, paid, aimed and fired; the rival walks by his own
## stick. The bystander's eye is the film's only addition. "CUT in/out" lines are the frames ffmpeg keeps.
var m: DuelMatch
var eyes: Camera3D
var watched: Fighter
var looked := Vector3.ZERO
var eye := Vector3.ZERO
var lift := 0.0                # (how much of the victim's rise the look follows)
var steps_with := 0.0          # (how much of his way the bystander walks along)
var soft := 5.0
var stick := Vector2.ZERO      # (the rival's own stick, in his own look)
var gaze := Vector3.INF        # (where the rival looks; INF: at whoever casts at him)
var frame := 0
var clock := 0
var rolling := false
var home_at := Vector3.ZERO
var seen := {}
var lead := 0.0
var trace := false


func _ready() -> void:
	t = self
	process_priority = 1000
	process_mode = Node.PROCESS_MODE_ALWAYS
	trace = _env("TRACE", "") != ""
	get_viewport().scaling_3d_scale = float(_env("SCALE3D", "1.0"))
	get_viewport().disable_3d = true
	Engine.max_physics_steps_per_frame = 8
	_run.call_deferred()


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


func _physics_process(_dt: float) -> void:
	clock += 1
	if not is_instance_valid(m) or m.phase != "fight" or m.court.wizards.size() < 2:
		return
	var f := m.wizard(1).f
	if not is_instance_valid(f) or not f.alive:
		return
	m.inputs[1].move_axis = stick
	aim_at(m, gaze if gaze.is_finite() else m.wizard(0).f.torso.global_position, 1)
	if trace and rolling and clock % 12 == 0:
		var kb := Knockback.current
		print("TRACE ", frame, " flight ", kb != null and kb.flights.has(f.get_instance_id()), " at ", f.torso.global_position.snappedf(0.01), " ", f.state, " v ", Knockback.com_velocity(f).snappedf(0.1))
	var u := pairs_of(m)
	if u != null and is_instance_valid(u.last):
		for what: String in u.last.told:
			if not seen.has(what):
				seen[what] = frame
				print("FILM note ", what, " frame ", frame, " t ", snappedf(u.last.age, 0.01), " ", str(u.last.told[what]).left(90))


func _process(dt: float) -> void:
	frame += 1
	if not is_instance_valid(eyes) or not is_instance_valid(watched) or not is_instance_valid(watched.torso):
		return
	var at := watched.torso.global_position
	var to := Vector3(at.x, lerpf(home_at.y, at.y, lift), at.z)
	looked = looked.lerp(to, 1.0 - exp(-dt * soft))
	eyes.global_position = eye + (looked - home_at) * Vector3(steps_with, 0.35, steps_with)
	eyes.look_at(looked + Vector3.UP * lead)
	eyes.make_current()


func _roll(on: bool) -> void:
	if on == rolling:
		return
	rolling = on
	get_viewport().disable_3d = not on
	print("CUT ", "in " if on else "out ", frame)


## The bystander: `side` metres to the side of the line between the two, `ahead` of the victim towards the caster, `up` over the floor.
func _stand_by(side: float, ahead: float, up: float, fov: float, high := 0.0) -> void:
	var o := _env("EYE", "").split_floats(",")
	if o.size() == 3:
		side = o[0]
		ahead = o[1]
		up = o[2]
	watched = m.wizard(1).f
	var him := watched.torso.global_position
	var way := (m.wizard(0).f.torso.global_position - him).slide(UP).normalized()
	eyes = Camera3D.new()
	eyes.fov = float(_env("FOV", str(fov)))
	eyes.near = 0.04
	add_child(eyes)
	eye = him.slide(UP) + way.cross(UP) * side + way * ahead + UP * up
	home_at = him
	looked = him
	lead = float(_env("LEAD", str(high)))


func _duel(o := {}) -> void:
	Tuning.entry("party.first_s").value = 80.0     # (none of the room's own events in the picture)
	m = await lab_match([], {"headless": false, "seed": int(_env("SEED", "7")), "school_lab": false, "party": true, "foe": "still", "book": wide(),
		"probe": true, "first_matches": false, "arena": _env("ARENA", "courtyard"), "round_s": 90.0, "final_test_at_s": 89.0}.merged(o, true))
	for l: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false


func _place(me: Vector3, him: Vector3) -> void:
	m.wizard(0).f.teleport(_at("ME", me), true)
	m.wizard(1).f.teleport(_at("HIM", him), true)
	await Kit.steps(self, 60)
	aim_at(m, m.wizard(1).f.torso.global_position)
	await Kit.steps(self, 4)


func _signs(pair: String) -> Array:
	return Array(pair.split("+")).map(func(s): return Grammar.school(s).symbol)


## Draws `pair` until it stands charged at the wand tip (a Burst or a Nova goes at the pen's release).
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


func _part(name_: String, ahead := 0.0) -> Callable:
	return func() -> Vector3:
		var f := m.wizard(1).f
		var p: VoxelPart = f.by_name.get(name_, f.torso)
		return p.global_position + f.torso.linear_velocity.slide(UP) * ahead


func _told(what: String, most := 240) -> bool:
	return await until(most, func(): return seen.has(what))


func _run() -> void:
	await _duel()
	var take := _env("TAKE", "map")
	await call("_take_" + take)
	_roll(false)
	var f := m.wizard(1).f
	print("FILM end frame ", frame, " ", f.state, " alive ", f.alive, " notes ", seen)
	var u := pairs_of(m)
	if u != null and is_instance_valid(u.last):
		var ev: CastEvent = u.last.ev
		print("FILM cast ", ev.spec.subject, "+", ev.spec.payload, "/", ev.spec.form, " mana ", ev.mana_before, " -> ", ev.mana_after)
	get_tree().quit()


func _take_map() -> void:
	for b: Breakable in Breakable.all:
		if m.court.is_ancestor_of(b) and b.global_position.y < 1.2:
			print("MAP ", b.model, " ", b.name, " ", b.global_position.snappedf(0.1))
	var top := Camera3D.new()
	top.projection = Camera3D.PROJECTION_ORTHOGONAL
	top.size = 22.0
	add_child(top)
	top.global_position = Vector3(0, 14, 0)
	top.look_at(Vector3.ZERO, Vector3.FORWARD)
	top.make_current()
	get_viewport().disable_3d = false
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_env("OUT", "/tmp") + "/map.png")


## The north walk of the courtyard: warm wall lamps behind, no bell, lantern or column in the lane. The bystander stands to the south.
const Z := -5.7


## He strides in, the hat comes down over his eyes, he gropes on blind, stops and lifts it.
func _take_hood() -> void:
	await _place(Vector3(-4.4, 0, Z), Vector3(0.6, 0, Z))
	await _charge("shadow+telekinesis", _env("FORM", "bolt"))
	_stand_by(-2.6, 1.6, 1.6, 46.0, 0.12)
	steps_with = 0.35
	_roll(true)
	stick = Vector2(0, 0.6)
	await Kit.steps(self, 40)
	await _fire(_part("torso", 0.2))
	await _told("covered", 120)
	var from := m.wizard(1).f.torso.global_position
	# (Blind he sets off smartly, first the wrong way and then for the wall. He takes no hand to the brim: the empty hand is
	# the Ward's, and its plank stands in the middle of the joke. The hood opens by itself.)
	gaze = from + Vector3(2.5, -0.4, 1.4)
	stick = Vector2(0, 1.0)
	await Kit.steps(self, 80)
	gaze = from + Vector3(-1.4, -0.4, -3)
	await _told("released", 260)
	stick = Vector2.ZERO
	await Kit.steps(self, 20)
	gaze = Vector3.INF               # (and there he is again)
	await Kit.steps(self, 50)
	stick = Vector2(0, 0.6)
	await Kit.steps(self, 200)


## The slug lodges, a boxing glove springs out of it, taps him, winds up and uppercuts him out from under his hat.
func _take_turncoat() -> void:
	await _place(Vector3(-4.8, 0, Z), Vector3(-0.6, 0, Z))
	await _charge("metal+animation", _env("FORM", "bolt"))
	_stand_by(-3.0, 0.3, 1.5, 48.0, 0.25)
	lift = 0.5
	steps_with = 0.6
	_roll(true)
	gaze = m.wizard(1).f.torso.global_position + Vector3(-2.5, 0, 3)     # (his chest to the bystander)
	stick = Vector2(-0.2, 0.4)
	await Kit.steps(self, 40)
	await _fire(_part("torso", 0.2))
	stick = Vector2(0, 0.2)
	await _told("uppercut", 260)
	stick = Vector2.ZERO
	await Kit.steps(self, 260)


## His stick, held towards a place on the floor until he is there.
func _walk(to: Vector3, k := 0.7, most := 300, near := 0.18) -> void:
	var f := m.wizard(1).f
	for i in most:
		var d := (to - f.torso.global_position).slide(UP)
		if d.length() < near or f.state != "stand":
			break
		var ahead := ((gaze if gaze.is_finite() else m.wizard(0).f.torso.global_position) - f.torso.global_position).slide(UP).normalized()
		d = d.normalized() * k
		stick = Vector2(d.dot(ahead.cross(UP)), d.dot(ahead))
		await Kit.steps(self, 1)
	stick = Vector2.ZERO


## A hole opens under him and four over the yard: he comes out of one of them.
func _take_shell() -> void:
	await _place(Vector3(-3.9, 0, Z), Vector3(0.7, 0, Z + 0.3))
	await _charge("illusion+space", _env("FORM", "bolt"))
	_stand_at(Vector3(-0.35, 1.5, -0.9), 52.0, 0.45)
	lift = 0.2
	soft = 1.6
	steps_with = 0.0
	_roll(true)
	stick = Vector2(0.5, 0.2)
	await Kit.steps(self, 36)
	await _fire(_part("torso", 0.2))
	await _told("four", 160)
	stick = Vector2(-0.5, 0.0)       # (he makes for the edge of it, too slowly)
	await Kit.steps(self, 60)
	stick = Vector2.ZERO
	await Kit.steps(self, 200)
	stick = Vector2(0.3, -0.5)
	await Kit.steps(self, 190)


func _take_freefall() -> void:
	await _place(Vector3(-4.9, 0, Z), Vector3(0.0, 0, Z))
	await _charge("gravity+space", _env("FORM", "bolt"))
	_stand_by(-4.1, 0.7, 1.5, 54.0, 0.45)
	lift = 0.35
	_roll(true)
	stick = Vector2(0, 0.5)
	await Kit.steps(self, 24)
	await _fire(func(): return m.wizard(1).f.torso.global_position.slide(UP) + Vector3(-0.7, 0.02, 0))
	await Kit.steps(self, 40)
	stick = Vector2.ZERO
	await _told("landed", 420)
	await Kit.steps(self, 330)


## A practised hand: one sign, small and fast, gone at the pen's release.
func _quick(symbol: String, form: String) -> void:
	var c: Caster = m.casters[0]
	var how := {"symbols": [symbol], "ending": form, "noise": 0.0, "size": float(_env("QSIZE", "0.2")), "speed": float(_env("QSPEED", "1.6")),
		"comma_s": 0.3, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}
	var st := practised(c, [symbol], form, how, StrokeSynth.new(12))
	print("FILM quick ", symbol, " ", form, " takes ", snappedf(st.released_at, 0.01), " s, frame ", frame)
	await until(90, func(): return not c.in_grace())
	aim_at(m, m.wizard(1).f.torso.global_position)
	await draw(m.court, st, m.court.caster.wand_hand())
	print("FILM quick read ", c.last_event.spec.subject, "/", c.last_event.spec.form, " quality ", c.last_event.spec.quality, " charged ", m.court.caster.charged(), " as ", c.read_as, " frame ", frame)


## He swells, leaves the ground, and before he is down again a breath of air sends the balloon away.
func _take_balloon() -> void:
	await _place(Vector3(-4.4, 0, Z), Vector3(-1.5, 0, Z))
	await _charge("size+levitation", _env("FORM", "bolt"))
	_stand_by(-3.7, -0.5, 1.5, 54.0, 0.3)
	lift = 0.6
	steps_with = 0.5
	_roll(true)
	gaze = m.wizard(1).f.torso.global_position + Vector3(-3, 0, 1.6)
	stick = Vector2(0.2, 0.3)
	await Kit.steps(self, 40)
	await _fire(_part("torso", 0.2))
	await _told("inflated", 160)
	stick = Vector2.ZERO
	await _quick(Grammar.school("air").symbol, _env("FORM2", "bolt"))
	if m.court.caster.charged():
		await _fire(_part("torso", 0.1), false, 8)
	await Kit.steps(self, 230)
	stick = Vector2(0, 0.6)           # (down again: he marches on)
	await Kit.steps(self, 170)


func _stand_at(at: Vector3, fov: float, high := 0.0) -> void:
	_stand_by(1.0, 0.0, at.y, fov, high)
	eye = _at("CAM", at)
	eye.y = float(_env("CAMY", str(at.y)))


## Taken by the ankle, swung round, let go into the tea.
func _take_sling() -> void:
	await _place(Vector3(6.3, 0, -5.9), Vector3(5.5, 0, -3.0))
	await _charge("lightning+telekinesis", _env("FORM", "bolt"))
	_stand_at(Vector3(6.1, 1.5, 0.5), 57.0, -0.05)
	lift = 0.5
	steps_with = 0.1
	soft = 4.0
	_roll(true)
	stick = Vector2(0.15, -0.3)
	await Kit.steps(self, 30)
	await _fire(_part("torso", 0.1))
	stick = Vector2.ZERO
	await _told("swing", 60)
	await Kit.steps(self, 440)


## Weightless on the end of a ray: the light itself pushes him off, on tiptoe over the floor, into the bookcase.
func _take_sunmote() -> void:
	await _place(Vector3(2.5, 0, 1.5), Vector3(5.1, 0, 1.8))
	var form := _env("FORM", "beam")
	await _charge("light+levitation", form)
	_stand_at(Vector3(6.0, 1.5, -1.8), 58.0, 0.1)
	lift = 0.5
	steps_with = 0.1
	soft = 4.0
	_roll(true)
	stick = Vector2(0.4, -0.1)
	await Kit.steps(self, 36)
	await _fire(_part("torso", 0.1), form == "beam")
	stick = Vector2.ZERO
	for i in 170:
		if form == "beam":
			aim_at(m, m.wizard(1).f.torso.global_position)
		await Kit.steps(self, 1)
	if form == "beam":
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.steps(self, 260)
