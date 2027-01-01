extends "res://tests/book_look.gd"
## The open spellbook on the academy's lectern (book_stage.gd): pictures.   -- --probe book_look_open [open] [symbols] [words] [fifth] [hall]
const Stage := preload("res://scripts/ordan/book/book_stage.gd")
const Pages := preload("res://scripts/ordan/book/page_view.gd")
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
	if a.has("symbols"):
		await show_book([], View.SAYS)
		_twelve()
		stage._still = true
		stage.eye.global_transform = stage.look(1.0, 0.0)
		await shot("symbols", 10)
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
	if a.has("laying"):          # (the emblem lays itself: three moments)
		await show_book([keys[0], keys[1]], View.SAYS)
		page_of(keys[3])
		await get_tree().process_frame
		for i in 3:
			for n in 10:
				stage._run.clock = stage._run.times[i][1] - 0.15
				await get_tree().process_frame
			await shot("laying_%d" % i, 1)
	if a.has("open"):
		await show_book([keys[0], keys[1]], View.SAYS)
		page_of(keys[3])
		await get_tree().process_frame
		stage._run.clock = 99.0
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
	var pages := Pages.new()
	pages.favourites = four.duplicate()
	pages.says = says
	stage.open(pages)
	view = pages
	stage.eye.global_transform = stage.look()
	stage.eye.current = true
	await get_tree().process_frame


## Both leaves full of signs.
func _twelve() -> void:
	view._clear()
	for i in TWELVE.size():
		var e: Array = TWELVE[i]
		var row := {"subject": e[0], "payload": e[1], "form": e[2], "trace": [Vector2.ZERO, Vector2.ONE]}
		var x := (52 if i % 4 < 2 else 774) + 308 * (i % 2)
		var y := 36 + 240 * floori(i / 4.0)
		view._field = Rect2(x, y, 300, 180)
		view._solid("sign", view._field, {"parts": view._parts(row), "subject": e[0], "payload": e[1], "small": false, "end": true, "pen": 5.6, "edge": 6.0, "moves": false})
		view._told_apart(row, Rect2(x + 4, y + 190, 292, 34), 24)
