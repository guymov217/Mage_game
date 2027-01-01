extends "res://tests/book_look.gd"
## The open book where it really lies: on the lectern of the academy's library, seen by the reader's own camera.
##   -- --probe book_look_open [stills | words | symbols | plain]        SHOT_DIR=<folder>
var hub: AcademyHub


func _run() -> void:
	AcademyHub.probe_skip = ["lab", "wand_house", "yard", "towers"]
	hub = AcademyHub.open(self, false, "library")
	hub._toggle_book()
	await super()


func open(four: Array, says: Dictionary) -> void:
	if is_instance_valid(view):
		view.queue_free()
		await get_tree().process_frame
	view = View.new()
	view.favourites = four.duplicate()
	view.says = says
	view.lay_on(hub.book_stand(), hub.BOOK_ON)
	add_child(view)
	view.dress_as(hub.wizard)
	await get_tree().create_timer(0.6).timeout


func _stills(says: Dictionary, tag: String) -> void:
	await open([keys[0], keys[1]], says)
	page_of(keys[3])
	await shot("open" + tag, 30)
	if tag == "" and not OS.get_cmdline_user_args().has("more"):
		return
	await open(keys, says)
	view._select(4)
	view._toggle()
	get_viewport().gui_release_focus()
	await shot("fifth" + tag, 30)


## Twelve lines sewn on this book's own leaves, six on each.
func _symbols() -> void:
	await open([], View.SAYS)
	for covered: bool in [false, true]:
		view._clear()
		view._running.clear()
		for i in TWELVE.size():
			var e: Array = TWELVE[i]
			var row := {"subject": e[0], "payload": e[1], "form": e[2], "trace": [Vector2.ZERO, Vector2.ONE]}
			var leaf := i % 4 / 2
			var where := Rect2(66 + 714 * leaf + 296 * (i % 2), 34 + 244 * floori(i / 4.0), 288, 196)
			view.spread.sew(view._parts(row), View.Recipe.hues(e[0], e[1]), where, 7.6, 0.42, {})
			if covered:
				view._label(str(i + 1), int(where.position.x), int(where.end.y) + 2, 288, 34, 26, View.INK)
			else:
				view._told_apart(row, Rect2(where.position.x, where.end.y + 2, 288, 34), 25)
		await shot("symbols" + ("_covered" if covered else ""), 8)
