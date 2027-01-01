extends "res://tests/pair_duel_kit.gd"
## The spellbook in the off hand, for the eye (docs/tech/spellbook.md): a real duel, real keys, the game's own camera.
##   -- --probe film_book look <folder> <arena> [left] [lang=xx] [low]    stills: at his side, held up, leafed, from the front
##   -- --probe film_book same [bare|read]                                    headless: the same duel with shut books and without
##   -- --probe film_book battle                                         the film: under fire, leaf, draw, hit, struck shut
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const PAGES := [["earth", "", "bolt"], ["earth", "fire", "wall"], ["fire", "water", "bolt"], ["ice", "water", "beam"]]
var m: DuelMatch
var args: PackedStringArray
var chase := true
var strafe := 0.0
var side_cam: Camera3D


func _ready() -> void:
	t = self
	args = OS.get_cmdline_user_args()
	_run.call_deferred()


func check(ok: bool, why: String) -> bool:
	print("BOOK ", "ok " if ok else "BAD ", why)
	return ok


func has(word: String) -> bool:
	return args.has(word)


func _run() -> void:
	for a in args:
		if a.begins_with("lang="):
			Loc.apply(a.trim_prefix("lang="))
	if has("low"):
		var st: Dictionary = Save.get_value("settings", {}).duplicate()
		st.quality = "low"
		Save.set_value("settings", st)
	for i in range(PAGES.size() - 1, -1, -1):
		var p: Array = PAGES[i]
		Book.record({"subject": p[0], "payload": p[1], "form": p[2], "outcome": "known"})
	if has("same"):
		await _same()
	elif has("look"):
		await _look()
	else:
		await _battle()
	get_tree().quit()


## One duel of one seed against a bot, in a process of its own: where both bodies are, every second (with "bare": nobody has a
## book at all; with "read": his is opened and put away at set seconds).  -- --probe film_book same [bare|read]
func _same() -> void:
	m = await duel({"headless": true, "foe": "bot", "bot_tier": 3, "seed": 17, "probe": true, "round_s": 60.0, "final_test_at_s": 50.0, "ranked": true})
	if has("bare"):
		for s in 2:
			DuelMatch.Book.of(m.wizard(s)).free()
		if DuelMatch.Glance.of(m.court) != null:
			DuelMatch.Glance.of(m.court).free()
	for i in 12:
		if has("read") and i % 2:
			m.inputs[0].book(i % 4 == 1)
		await Kit.steps(self, 120)
		print("SAME %d %s %s %s %s" % [i, m.wizard(0).f.torso.global_position, m.wizard(1).f.torso.global_position, m.court.rules.losses(), hash(var_to_str(m.round_log))])


func _open(arena: String, o := {}) -> void:
	var setup := {"headless": false, "arena": arena, "clear_lane": true, "round_s": 180.0, "final_test_at_s": 155.0, "probe": true,
		"max_rounds": 1, "rounds_to_win": 1, "seed": 17}
	setup.merge(o, true)
	m = await duel(setup)
	m.inputs[0].human = true      # (real keys and mouse from here on; the clock stays the film's)
	m.inputs[0].capture_mouse = false


func wheel(way := 1) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN if way > 0 else MOUSE_BUTTON_WHEEL_UP
		e.pressed = down
		Input.parse_input_event(e)
		await frames(2)


func _physics_process(_dt: float) -> void:
	if m == null or not is_instance_valid(m.court) or m.phase != "fight" or has("same"):
		return
	var me := m.wizard(0).f
	var foe := m.wizard(1).f
	if chase and not m.inputs[0].drawing and is_instance_valid(foe.torso):
		aim_at(m, foe.torso.global_position + UP * 0.1)
	if not m.inputs[1].drawing and is_instance_valid(me.torso):
		aim_at(m, me.torso.global_position, 1)
	m.inputs[1].move_axis = Vector2(strafe * 0.6 * cos(m.clock * 1.5), 0)


## The world is drawn for the pictures only: a frame takes seconds on a machine without a card.
func shot(name_: String) -> void:
	get_viewport().disable_3d = false
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(args[args.find("look") + 1].path_join(name_ + ".jpg"), 0.92)
	get_viewport().disable_3d = true


func _look() -> void:
	var at := args.find("look")
	var arena := args[at + 2]
	get_viewport().disable_3d = true
	await _open(arena)
	var ci: CasterInput = m.inputs[0]
	if has("left"):
		ci.swap_hand()
		await frames(90)
	await frames(60)
	await shot("0_shut")
	var t0 := Time.get_ticks_usec()
	await key_ev(KEY_F, true)
	print("BOOK open ms ", (Time.get_ticks_usec() - t0) / 1000.0)
	await frames(70)
	await shot("1_up")
	await key_ev(KEY_F, false)
	await frames(50)
	await shot("2_side")
	for i in 3:
		await wheel()
		if i == 0:
			await frames(14)
			await shot("3_leaf")
		await frames(60)
		await shot("%d_page%d" % [4 + i, i + 2])
	var v: Node3D = DuelMatch.Book.of(m.wizard(0)).volume
	var cam: MagisterCam = ci.cam
	var box := Rect2(cam.unproject_position(v.global_transform * Vector3(0, 0, 0)), Vector2.ZERO)
	for x in [-0.47, 0.47]:
		for y in [-0.26, 0.26]:
			box = box.expand(cam.unproject_position(v.global_transform * Vector3(x, y, 0.0)))
	var screen := get_viewport().get_visible_rect()
	print("BOOK box ", box, " screen ", screen.size, " rival ", cam.unproject_position(m.wizard(1).f.torso.global_position))
	# From the rival's side, and over his shoulder from behind by somebody else.
	side_cam = Camera3D.new()
	side_cam.fov = 40.0
	m.court.add_child(side_cam)
	var me := m.wizard(0).f.torso.global_position
	var fwd: Vector3 = ci.cam.flat_forward()
	for view: Array in [["7_front", fwd * 3.4 + fwd.cross(UP) * -1.1], ["8_side", fwd.cross(UP) * -3.3 + fwd * 0.6], ["9_behind", -fwd * 2.6 + fwd.cross(UP) * -0.7 + UP * 0.5]]:
		side_cam.global_position = me + view[1] + UP * 0.35
		side_cam.look_at(me + fwd * 0.15 + UP * 0.1)
		side_cam.current = true
		await frames(4)
		await shot(view[0])
	# Struck shut, seen from the front.
	side_cam.global_position = me + fwd * 3.2 - fwd.cross(UP) * 1.9 + UP * 0.3
	side_cam.look_at(me + UP * 0.1)
	Kit.cut(m.wizard(0).f, "R", 14.0)
	for i in 6:
		await frames(9 if i < 4 else 24)
		await shot("a_struck%d" % i)
	print("BOOK shut by ", DuelMatch.Book.of(m.wizard(0)).last)


## A stroke at the speed of a hand, on the physics clock (the film draws 24 pictures a second).
func pen(seat: int, symbols: Array, ending: String, aim: Callable) -> bool:
	var ci: CasterInput = m.inputs[seat]
	aim.call()
	var st := pair_stroke(m, symbols, ending, 0.2, 0, seat)
	ci.press(ci.wand_hand())
	var i := 1
	var n := 0
	while i < st.size() or n / 120.0 < maxf(st.released_at, st.times[-1]):
		n += 1
		while i < st.size() and st.times[i] <= n / 120.0:
			ci.look(st.points[i] - st.points[i - 1])
			i += 1
		await get_tree().physics_frame
	ci.unpress(ci.wand_hand())
	await Kit.steps(self, 2)
	return check(ci.charged(), "seat %d drew %s" % [seat, symbols])


func fire(seat: int, at: Vector3) -> void:
	aim_at(m, at, seat)
	m.inputs[seat].press(m.inputs[seat].wand_hand())
	await Kit.steps(self, 4)
	m.inputs[seat].unpress(m.inputs[seat].wand_hand())


## The rival's Bolt, `off` beside him.
func rival(symbols: Array, off: Vector3) -> void:
	m.casters[1].pool.mana = 100.0
	var to := func() -> void: aim_at(m, m.wizard(0).f.torso.global_position, 1)
	if await pen(1, symbols, "bolt", to):
		await Kit.steps(self, 12)
		await fire(1, m.wizard(0).f.torso.global_position + off)


func keys(code: int, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func roll() -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = down
		Input.parse_input_event(e)
	await Kit.steps(self, 4)


func _battle() -> void:
	get_viewport().disable_3d = true
	await _open("graveyard" if has("dark") else "bell_market")
	var hits := [0]
	m.wizard(1).f.hit_taken.connect(func(_f: Fighter, _r: Dictionary): hits[0] += 1)
	for i in 2:
		m.wizard(i).f.teleport([Vector3(-4.5, 0, 2.6), Vector3(1.7, 0, 0.5)][i], true)
	await Kit.steps(self, 120)
	get_viewport().disable_3d = false
	strafe = 1.0
	print("FILM start ", Engine.get_frames_drawn())
	rival(["M"], Vector3(0.0, 0.25, 1.5))
	await Kit.steps(self, 50)
	keys(KEY_A, true)
	await Kit.steps(self, 40)
	keys(KEY_F, true)                       # open, under fire
	await Kit.steps(self, 60)
	keys(KEY_A, false)
	await Kit.steps(self, 170)
	await roll()
	rival(["wave"], Vector3(0.0, 0.2, -1.5))
	await Kit.steps(self, 70)
	keys(KEY_D, true)
	await Kit.steps(self, 170)
	await roll()
	keys(KEY_D, false)
	await Kit.steps(self, 250)
	keys(KEY_F, false)
	await Kit.steps(self, 60)
	var card: Dictionary = DuelMatch.Glance.of(m.court).cards[DuelMatch.Glance.of(m.court).page]
	print("FILM page ", card.name)
	chase = false
	var foe := func() -> void: aim_at(m, m.wizard(1).f.torso.global_position + UP * 0.1)
	check(DuelMatch.Book.is_open(m.wizard(0)), "open while he draws")
	strafe = 0.0
	if await pen(0, [card.a] if card.b == "" else [card.a, card.b], card.form, foe):
		check(DuelMatch.Book.is_open(m.wizard(0)), "still open, the spell drawn")
		chase = true
		await Kit.steps(self, 40)
		chase = false
		await fire(0, m.wizard(1).f.torso.global_position + UP * 0.1)
	check(not DuelMatch.Book.is_open(m.wizard(0)), "used: put away")
	chase = true
	await Kit.steps(self, 190)
	check(hits[0] > 0, "the rival was hit")
	# From the side: the whole man with his book, and the blow.
	strafe = 0.3
	side_cam = Camera3D.new()
	side_cam.fov = 38.0
	m.court.add_child(side_cam)
	var me := m.wizard(0).f.torso.global_position
	var fwd: Vector3 = m.inputs[0].cam.flat_forward()
	side_cam.global_position = me + fwd * 3.3 - fwd.cross(UP) * 1.3 + UP * 0.35
	side_cam.look_at(me + fwd * 0.2 - UP * 0.15)
	side_cam.current = true
	await Kit.steps(self, 24)
	keys(KEY_F, true)
	await Kit.steps(self, 130)
	rival(["M"], Vector3.ZERO)
	await Kit.steps(self, 60)
	await roll()
	keys(KEY_F, false)
	for i in 300:
		await Kit.steps(self, 1)
		if not DuelMatch.Book.is_open(m.wizard(0)):
			break
	print("FILM shut by ", DuelMatch.Book.of(m.wizard(0)).last)
	await Kit.steps(self, 200)
	print("FILM end ", Engine.get_frames_drawn())
