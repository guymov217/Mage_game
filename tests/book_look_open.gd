extends "res://tests/book_look.gd"
## The open spellbook on the academy's lectern (book_stage.gd): pictures.   -- --probe book_look_open [open] [twelve] [words] [fifth] [hall] [session] [standing] [press] [blind]
## twelve: the twelve hard pairs, each photographed on its own page; standing: four moments of the signs standing up.
const Stage := preload("res://scripts/ordan/book/book_stage.gd")
const Pages := preload("res://scripts/ordan/book/page_view.gd")
const Blind := preload("res://tests/book_blind.gd")
var covered := false
var hub: AcademyHub
var stage: Stage


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	if OS.get_environment("LANGUAGE") != "":
		Loc.apply(OS.get_environment("LANGUAGE"))
	_fill()
	AcademyHub.probe_skip = ["lab", "wand_house", "yard", "towers"]
	get_viewport().positional_shadow_atlas_size = 2048
	hub = AcademyHub.open(self, false, "court", false)
	if a.has("hall"):
		var cam := Camera3D.new()
		add_child(cam)
		cam.fov = 50
		cam.look_at_from_position(HubKit.at(-14.4, 9.6, 1.9), HubKit.at(-17.3, 8.3, 1.15))
		cam.current = true
		await shot("hall", 12)
	if a.has("words"):
		for code: String in TRIAL:
			Loc.apply(code)
			await show_book([keys[0], keys[1]], TRIAL[code])
			page_of(keys[3])
			await shot("open_" + code, 14)
		Loc.apply("en")
	if a.has("twelve"):
		await _twelve()
		_fill()
	if a.has("blind"):
		await _blind()
		_fill()
	if a.has("fifth"):
		await show_book(keys, View.SAYS)
		page_of(keys[1])
		await shot("full", 12)
		view._select(4)
		view._toggle()
		get_viewport().gui_release_focus()
		await shot("fifth", 12)
	if a.has("session"):          # (as the game opens it: at the lectern, and in the court)
		for at_lectern: bool in [true, false]:
			if is_instance_valid(stage):
				stage.queue_free()
			hub.book_open = at_lectern
			var cam := Camera3D.new()
			add_child(cam)
			cam.look_at_from_position(HubKit.at(-3, -9, 2.6), HubKit.at(0, 4, 1.4))
			cam.current = true
			view = Stage.read(hub, false)
			await shot("session_%d" % int(at_lectern), 30)
			view.queue_free()
			await get_tree().process_frame
	if a.has("standing"):
		await show_book(keys, View.SAYS)
		page_of(keys[1])
		await get_tree().process_frame
		await get_tree().process_frame
		var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
		for i in 4:
			stage._big.begin()
			stage._big.tick([0.0, 0.13, 0.27, 0.40][i])
			stage.set_process(false)
			out.blit_rect(await _leaf(), Rect2i(0, 0, 960, 540), Vector2i(960 * (i % 2), 540 * (i / 2)))
		stage.set_process(true)
		out.save_png(OS.get_environment("SHOT_DIR").path_join("standing_up.png"))
	if a.has("press"):          # (a real mouse on the solid book: the board "Next", the second row, the closing board)
		await show_book([keys[0], keys[1]], View.SAYS)
		print("PRESS boards ", view.sheet.find_children("*", "Button", true, false).map(func(b: Node) -> String: return "%s %s" % [(b as Button).text, (b as Button).get_rect()]))
		view.closed.connect(func() -> void: print("PRESS closed"))
		for what: String in ["Next", "row", "Close the book"]:
			await get_tree().process_frame
			var was := str(view.active)
			for b: Node in view.sheet.find_children("*", "Button", true, false):
				if b is Button and not b.disabled and ((b as Button).text.begins_with(what) or (what == "row" and (b as Button).get_rect().has_point(Vector2(300, 320)))):
					await _click((b as Button).get_rect().get_center())
					break
			print("PRESS %s: %s -> %s" % [what, was, str(view.active) if is_instance_valid(view) else "gone"])
	if a.has("open"):
		await show_book(keys, View.SAYS)
		page_of(keys[1])
		await get_tree().process_frame
		await get_tree().process_frame
		stage._big.lie()
		await shot("open", 12)
	get_tree().quit()


func _fill() -> void:
	Save.set_value(Book.SAVE_KEY, [])
	var all := OTHERS + FOUR
	for i in all.size():
		var r: Array = all[i]
		for k in 1 + (i * 5) % 4:
			Book.record({"subject": r[0], "payload": r[1], "form": r[2], "outcome": "known", "trace": trace(r[0], r[1], r[2], i), "surface": "stone", "effect": ""})
	keys = FOUR.map(func(r: Array) -> String: return Book.key_for(r[0], r[1], r[2]))


func show_book(four: Array, says: Dictionary) -> void:
	if is_instance_valid(stage):
		stage.queue_free()
		await get_tree().process_frame
	hub.lying_book.hide()
	stage = Stage.new()
	hub.add_child(stage)
	stage.global_transform = hub.lectern_rest()
	var pages := Covered.new() if covered else Pages.new()
	pages.favourites = four.duplicate()
	pages.says = says
	stage.open(pages)
	view = pages
	stage.eye.global_transform = stage.look()
	stage.eye.current = true
	await get_tree().process_frame


const HARD := [["earth", "fire", "wall"], ["air", "blood", "bolt"], ["air", "shadow", "wall"], ["ice", "psychic", "beam"], ["lightning", "light", "raise"],
	["fire", "time", "wall"], ["water", "earth", "rune"], ["psychic", "arcane", "bolt"], ["gravity", "necromancy", "raise"], ["fire", "blades", "imbue"],
	["beasts", "nature", "raise"], ["sound", "chaos", "orbit"]]


## The open spell's part of the picture, as it stands on the page.
func _leaf(margin := Vector2(30, 52), to := Vector2i(960, 540)) -> Image:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	var f := Pages.BIG.grow_individual(margin.x, margin.y, margin.x, minf(margin.y, 20))
	var box := Rect2()
	for p: Vector2 in [f.position, Vector2(f.end.x, f.position.y), f.end, Vector2(f.position.x, f.end.y)]:
		var q := stage.eye.unproject_position(stage.book.right.to_global(Stage.spot(p, 1))) * (float(im.get_height()) / stage.eye.get_viewport().get_visible_rect().size.y)
		box = Rect2(q, Vector2.ZERO) if box == Rect2() else box.expand(q)
	if to == Vector2i.ZERO:          # (as large as it is)
		return im.get_region(Rect2i(box))
	var high := maxf(box.size.y, box.size.x * to.y / to.x)
	box = Rect2(box.get_center() - Vector2(high * to.x / to.y, high) * 0.5, Vector2(high * to.x / to.y, high))
	var part := im.get_region(Rect2i(box))
	part.resize(to.x, to.y, Image.INTERPOLATE_LANCZOS)
	return part


func _twelve() -> void:
	Save.set_value(Book.SAVE_KEY, [])
	for i in HARD.size():
		Book.record({"subject": HARD[i][0], "payload": HARD[i][1], "form": HARD[i][2], "outcome": "known", "trace": trace(HARD[i][0], HARD[i][1], HARD[i][2], i), "surface": "stone", "effect": ""})
	await show_book([], View.SAYS)
	var out := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
	for i in HARD.size():
		page_of(Book.key_for(HARD[i][0], HARD[i][1], HARD[i][2]))
		await get_tree().process_frame
		await get_tree().process_frame
		stage._big.lie()
		out.blit_rect(await _leaf(Vector2(6, 118), Vector2i(480, 360)), Rect2i(0, 0, 480, 360), Vector2i(480 * (i % 4), 360 * (i / 4)))
	out.save_png(OS.get_environment("SHOT_DIR").path_join("twelve.png"))


## The open page with nothing on it that could be read.
class Covered extends Pages:
	func _told_apart(_row: Dictionary, _where: Rect2, _px: int) -> void:
		pass

	func _heading(_row: Dictionary) -> void:
		pass

	func _details(_row: Dictionary) -> void:
		pass


## The blind test's pages (book_blind.gd), as large as they stand on the screen.
func _blind() -> void:
	Save.set_value(Book.SAVE_KEY, [])
	for r: Array in Blind.PAIRS:
		Book.record({"subject": r[0], "payload": r[1], "form": r[2], "outcome": "known", "trace": trace("fire", "", "bolt", 1), "surface": "stone", "effect": ""})
	covered = true
	await show_book([], View.SAYS)
	for n in Blind.PAIRS.size():
		var r := Blind.of("page", n)
		page_of(Book.key_for(r[0], r[1], r[2]))
		await get_tree().process_frame
		await get_tree().process_frame
		stage._big.lie()
		(await _leaf(Vector2(8, 8), Vector2i.ZERO)).save_png(OS.get_environment("SHOT_DIR").path_join(Blind.name_of("page", n) + ".png"))
	covered = false


func _click(at: Vector2) -> void:
	for y in range(10, int(get_viewport().get_visible_rect().size.y), 6):
		for x in range(10, int(get_viewport().get_visible_rect().size.x), 6):
			if stage.find(Vector2(x, y)).distance_to(at) < 8.0:
				for down: bool in [true, false]:
					var e := InputEventMouseButton.new()
					e.button_index = MOUSE_BUTTON_LEFT
					e.pressed = down
					e.position = Vector2(x, y)
					e.global_position = e.position
					get_viewport().push_input(e, true)
					await get_tree().process_frame
				print("PRESS at ", Vector2(x, y), " for ", at)
				return
	print("PRESS nothing at ", at)
