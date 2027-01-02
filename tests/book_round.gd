extends "res://tests/film_book.gd"
## The spellbook as the game has it, in a real duel, photographed at full size.   SHOT_DIR=<folder>  LANGUAGE=<code>
##   -- --probe book_round battle <arena> [name]     his own view with the book held up, and from close by: <name>.png, <name>_close.png
##   -- --probe book_round rival <arena>     what the one he fights sees of it: rival.png, rival_close.png
##   -- --probe book_round blind hand | market | library      the blind test: only the two leaves, no words, no ribbons: hand_01.png ..
##                                                            hand: in the market at 1280x720; the other two at 1920x1080
const Blind := preload("res://tests/book_blind.gd")
const FOUR := [["ice", "water", "beam"], ["earth", "fire", "wall"], ["telekinesis", "", "bolt"], ["lightning", "water", "rune"]]
const SPOTS := {"bell_market": [Vector3(-4.5, 0, 2.6), Vector3(3.6, 0, -1.2)]}


func _run() -> void:
	if OS.get_environment("LANGUAGE") != "":
		Loc.apply(OS.get_environment("LANGUAGE"))
	for i in range(FOUR.size() - 1, -1, -1):
		Book.record({"subject": FOUR[i][0], "payload": FOUR[i][1], "form": FOUR[i][2], "outcome": "known"})
	Book.set_ribbons(FOUR.map(func(r: Array) -> String: return Book.key_for(r[0], r[1], r[2])))
	get_viewport().disable_3d = true
	if has("blind"):
		await _hand(args[args.find("blind") + 1])
	elif has("rival"):
		await _rival(args[args.find("rival") + 1])
	else:
		var at := args.find("battle")
		await _real(args[at + 1], args[at + 2] if args.size() > at + 2 else "battle")
	get_tree().quit()


func frames(n: int) -> void:
	await Kit.steps(self, n)


func _up(arena: String) -> Node3D:
	await _open(arena)
	m.casters[0].drop_charge("dropped")
	if SPOTS.has(arena):
		for i in 2:
			m.wizard(i).f.teleport(SPOTS[arena][i], true)
	await frames(100)
	await key_ev(KEY_F, true)
	await frames(50)
	await wheel()
	await frames(90)
	return DuelMatch.Book.of(m.wizard(0)).volume


func still(name_: String, box := Rect2i()) -> void:
	get_viewport().disable_3d = false
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	(im if box.size == Vector2i.ZERO else im.get_region(box)).save_png(OS.get_environment("SHOT_DIR").path_join(name_ + ".png"))
	get_viewport().disable_3d = true
	print("ROUND ", name_, " ", box, " ", im.get_size())


func _real(arena: String, name_: String) -> void:
	var v := await _up(arena)
	# From close by, everything as he himself sees it: the world stands still meanwhile.
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	v.process_mode = Node.PROCESS_MODE_DISABLED
	var cam: MagisterCam = m.inputs[0].cam
	var fwd := cam.flat_forward()
	var left := -fwd.cross(UP)
	side_cam = Camera3D.new()
	side_cam.fov = 42.0
	add_child(side_cam)
	side_cam.look_at_from_position(v.global_position - fwd * 1.75 + left * 0.10 + UP * 0.16, v.global_position + left * 0.04 - UP * 0.03)
	side_cam.current = true
	await still(name_ + "_close")
	side_cam.queue_free()
	cam.current = true
	v.process_mode = Node.PROCESS_MODE_INHERIT
	get_tree().paused = false
	# And his own view, while the rival has a spell on his wand.
	m.casters[1].symbols = ["M"]
	m.casters[1].pool.mana = Tuning.f("mana.max")
	await pen(1, ["M"], "bolt", func() -> void: aim_at(m, m.wizard(0).f.torso.global_position, 1))
	await frames(20)
	check(DuelMatch.Book.is_open(m.wizard(0)), "the book is open in his hand")
	await still(name_)


## From behind the other one's shoulder, as his own camera stands, and from two steps before the reader.
func _rival(arena: String) -> void:
	var v := await _up(arena)
	var him := m.wizard(1).f.torso.global_position
	var me := m.wizard(0).f.torso.global_position
	var to := (me - him).normalized()
	side_cam = Camera3D.new()
	add_child(side_cam)
	side_cam.current = true
	side_cam.fov = m.inputs[0].cam.fov
	side_cam.look_at_from_position(him - to * 2.6 + to.cross(UP) * 0.7 + UP * 1.0, me + UP * 0.3)
	await frames(6)
	await still("rival")
	side_cam.fov = 45.0
	side_cam.look_at_from_position(me + to * -2.6 + to.cross(UP) * 0.5 + UP * 0.9, me + UP * 0.3)
	await frames(6)
	await still("rival_close")


func _hand(kind: String) -> void:
	var v := await _up("library" if kind == "library" else "bell_market")
	for n in Blind.PAIRS.size():
		var r := Blind.of(kind, n)
		var card := {"name": "", "form": r[2], "a": String(Grammar.school(r[0]).symbol), "b": String(Grammar.school(r[1]).symbol), "school_a": r[0], "school_b": r[1], "inverse": false}
		v.set_recipe(card, [], 0)
		for l: Label3D in v._heads + v._tails:
			l.text = ""
		for c: Node3D in v._leaves[v._shown]:
			c.lie()
		await frames(4)
		var cam: Camera3D = m.inputs[0].cam
		var to := Vector2(DisplayServer.window_get_size()) * 0.5 / cam.unproject_position(cam.global_transform * Vector3(0, 0, -5))          # (from the canvas to the picture)
		var box: Rect2 = v.screen_box(cam)
		await still(Blind.name_of(kind, n), Rect2i(Rect2(box.position * to, box.size * to).grow(4.0)))
