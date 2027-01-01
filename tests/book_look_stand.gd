extends "res://tests/book_look.gd"
## The open spellbook as the solid thing it is, in the academy's library, lit by that room (book_stand.gd).
##   -- --probe book_look_stand [open] [symbols] [words] [shelf]       SHOT_DIR=<folder>
## open: a pair's page with two ribbons in. symbols: twelve spells on the pages of six such books. words: German and Russian.
## shelf: the book beside the academy's own things, at one scale.
const Stand := preload("res://scripts/ordan/book/book_stand.gd")
const HALL := Vector2(-17.0, 8.5)                  # (academy_hub.gd: the lectern)
var hub: AcademyHub
var stand: Stand


func _run() -> void:
	get_viewport().disable_3d = true
	seed(5)
	Save.set_value(Book.SAVE_KEY, [])
	var all := OTHERS + FOUR
	for i in all.size():
		var r: Array = all[i]
		for k in 1 + (i * 5) % 4:
			Book.record({"subject": r[0], "payload": r[1], "form": r[2], "outcome": "known", "trace": trace(r[0], r[1], r[2], i), "surface": "stone", "effect": ""})
	keys = FOUR.map(func(r: Array) -> String: return Book.key_for(r[0], r[1], r[2]))
	Engine.max_physics_steps_per_frame = 8
	hub = AcademyHub.open(self, false, "hub")
	hub.caster.capture_mouse = false
	for i in 40:
		await get_tree().process_frame
	hub.find_child("Lectern", true, false).visible = false
	for l: OmniLight3D in hub.find_children("*", "OmniLight3D", true, false):          # (the lectern's lamp hangs close over the taller stand)
		if l.global_position.distance_to(HubKit.at(HALL.x + 0.6, HALL.y, 2.6)) < 0.1:
			l.light_energy *= 0.62
	var a := OS.get_cmdline_user_args()
	if a.has("open") or a.has("words"):
		_set_up()
		if a.has("open"):
			_open({})
			await picture("open")
		if a.has("words"):
			for code: String in ["de", "ru"]:
				Loc.apply(code)
				_open(WORDS[code])
				await picture("open_" + code)
			Loc.apply("en")
	if a.has("symbols"):
		if stand != null:
			stand.queue_free()
		await _shelf_of_books()
	get_tree().quit()


# What the page says, in the two longest languages: only to see that it fits.
const WORDS := {
	"de": {"title": "Das Zauberbuch", "in": "Band einlegen", "out": "Band herausnehmen", "close": "Buch schließen  [B]", "lab": "Ins Labor", "scrolls": "Tintenrollen",
		"awards": "Erfolge", "filter": "Nach Schule filtern", "next": "Weiter", "back": "Zurück", "hold": "halten"},
	"ru": {"title": "Книга заклинаний", "in": "Вложить ленту", "out": "Вынуть ленту", "close": "Закрыть книгу  [B]", "lab": "В лабораторию", "scrolls": "Свитки",
		"awards": "Достижения", "filter": "По школам", "next": "Далее", "back": "Назад", "hold": "держать"}}


func _set_up() -> void:
	stand = Stand.new()
	hub.add_child(stand)
	stand.position = HubKit.at(HALL.x, HALL.y)
	stand.rotation.y = HubKit.yaw_to(1, 0)
	stand.eye.current = true


func _open(more: Dictionary) -> void:
	stand.says.merge(more, true)
	var rows := Book.entries()
	var find := func(key: String) -> Dictionary: return rows[rows.find_custom(func(r: Dictionary) -> bool: return r.key == key)]
	var kept := [find.call(keys[0]), find.call(keys[1])]
	var list := kept + [find.call(keys[3]), find.call(keys[2])] + rows.filter(func(r: Dictionary) -> bool: return r.key not in keys)
	stand.open(list, kept, 2)


func _shelf_of_books() -> void:
	var rack := Node3D.new()
	rack.add_child(Model.Art.make("spellbook_rack"))
	hub.add_child(rack)
	var turn := Basis(Vector3.UP, HubKit.yaw_to(1, 0))
	rack.transform = Transform3D(turn * Basis(Vector3.RIGHT, -0.30), HubKit.at(HALL.x, HALL.y, 1.15))
	for i in 6:
		var b := Model.new()
		rack.add_child(b)
		b.position = Vector3((i % 3 - 1) * 1.17, 0.445 - 0.87 * (i / 3), 0.155)
		for side in 2:
			var e: Array = TWELVE[i * 2 + side]
			b.show_one(side, {"school_a": e[0], "school_b": e[1], "form": e[2]}, Stand.spoken(e[0], e[1], e[2]))
	var eye := Camera3D.new()
	hub.add_child(eye)
	eye.fov = 40.0
	eye.look_at_from_position(rack.to_global(Vector3(0, -0.05, 2.62)), rack.to_global(Vector3(0, 0, 0)))
	eye.current = true
	await picture("symbols")


func picture(key: String) -> void:
	get_viewport().disable_3d = false
	await shot(key, 4)
	get_viewport().disable_3d = true
