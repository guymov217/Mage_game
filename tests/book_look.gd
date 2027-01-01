extends Node
## Pictures of the academy's book with its four ribbons (ribbon_view.gd), and what a frame of it costs.
##   -- --probe book_look [stills | words | film | cost | plain]        SHOT_DIR=<folder>   LANGUAGE=<code>
## stills: two of four, four, a fifth, an empty ribbon page. words: the longest languages. film: the mouse puts a ribbon in.
## plain: the other parts of the book in the same dress. cost: script time and draw calls.
const View := preload("res://scripts/ordan/book/ribbon_view.gd")
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Model := preload("res://scripts/ordan/book/book_model.gd")
const FOUR := [["ice", "water", "beam"], ["earth", "fire", "wall"], ["telekinesis", "", "bolt"], ["lightning", "water", "rune"]]
const OTHERS := [["air", "earth", "burst"], ["fire", "", "bolt"], ["water", "lightning", "wall"], ["ice", "", "wall"], ["fire", "air", "nova"],
	["earth", "", "raise"], ["air", "", "burst"], ["water", "ice", "bolt"]]
# What ribbon_view.gd says, in the two longest languages: only to see that it fits. The real texts go through i18n/ when it is installed.
const TRIAL := {
	"de": {"what": "Im Kampf F halten: Bänder aufschlagen", "in": "Band einlegen", "out": "Band herausnehmen", "no": "Jetzt nicht",
		"full": "Alle vier Bänder sind vergeben. Welches kommt heraus?"},
	"ru": {"what": "Удерживайте F в бою: откроются ленты", "in": "Вложить ленту", "out": "Вынуть ленту", "no": "Не сейчас",
		"full": "Все четыре ленты заняты. Какую вынуть?"}}
var view: View
var keys := []


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var lang := OS.get_environment("LANGUAGE")
	if lang != "":
		Loc.apply(lang)
	Save.set_value(Book.SAVE_KEY, [])
	var all := OTHERS + FOUR
	for i in all.size():
		var r: Array = all[i]
		for k in 1 + (i * 5) % 4:
			Book.record({"subject": r[0], "payload": r[1], "form": r[2], "outcome": "known", "trace": trace(r[0], r[1], r[2], i), "surface": "stone", "effect": ""})
	keys = FOUR.map(func(r: Array) -> String: return Book.key_for(r[0], r[1], r[2]))
	if a.has("film"):
		await _film()
	elif a.has("cost"):
		await _cost()
	elif a.has("plain"):
		await _plain()
	elif a.has("symbols"):
		await _symbols()
	elif a.has("model"):
		await _model()
	elif a.has("words"):
		for code: String in TRIAL:
			Loc.apply(code)
			await _stills(TRIAL[code], "_" + code)
	else:
		await _stills(View.SAYS, "")
	get_tree().quit()


func open(four: Array, says: Dictionary) -> void:
	if is_instance_valid(view):
		view.queue_free()
		await get_tree().process_frame
	view = View.new()
	view.favourites = four.duplicate()
	view.says = says
	add_child(view)
	await get_tree().process_frame


func page_of(key: String) -> void:
	view._select(view.rows.find_custom(func(r: Dictionary) -> bool: return r.get("key") == key))


func _stills(says: Dictionary, tag: String) -> void:
	await open([keys[0], keys[1]], says)
	page_of(keys[3])
	await shot("choose" + tag, 50)
	await open(keys, says)
	page_of(keys[1])
	await shot("full" + tag, 50)
	view._select(4)
	view._toggle()
	get_viewport().gui_release_focus()
	await shot("fifth" + tag, 50)


func _plain() -> void:
	await open(keys, View.SAYS)
	view._select(6)
	view._filter()
	(view.sheet.get_node("RibbonButton") as Button).grab_focus()
	await shot("filter", 40)
	view._open_scrolls()
	await shot("scrolls", 6)
	view._open_awards(view._select.bind(0))
	await shot("awards", 6)
	view._medals[3].merge({"earned": true, "count": view._medals[3].total}, true)
	view._award_page(3)
	await shot("award", 6)
	view._medal = -1
	view._show_seal = true
	view._clear()
	view._seal_ink()
	view.sheet.queue_redraw()
	await shot("seal", 6)
	Save.set_value(Book.SAVE_KEY, [])
	await open([], View.SAYS)
	await shot("primer", 40)


const TWELVE := [["fire", "", "burst"], ["space", "", "bolt"], ["time", "", "wall"], ["shadow", "", "rune"], ["psychic", "", "beam"], ["gravity", "", "raise"],
	["lightning", "water", "rune"], ["earth", "fire", "wall"], ["ice", "water", "beam"], ["light", "", "nova"], ["nature", "", "mark"], ["air", "blood", "bolt"]]


## Twelve spells as the open page shows them, in one picture. covered: without their names, for who has to say what he would draw.
func _symbols() -> void:
	for covered: bool in [false, true]:
		var page := Control.new()
		page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(page)
		await get_tree().process_frame
		var k := page.size.x / 1920.0
		var sheet := Control.new()
		sheet.scale = Vector2(k, k)
		sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		page.add_child(sheet)
		var wall := Look.Cells.new(322, 182, 1)
		for y in 182:
			for x in 322:
				wall.put(x, y, 0, Look.Cells.wall(x + 7, y + 3, Look.Cells.CUTS[6].brick).darkened(0.12))
		var behind: ImageTexture = wall.picture()
		var fields := []
		sheet.draw.connect(func() -> void:
			sheet.draw_texture_rect(behind, Rect2(-6, -5, 324 * 6, 184 * 6), false)
			for f: Array in fields:
				Look.skin("field").draw(sheet.get_canvas_item(), f[0])
				if not covered:
					Look.skin("strip").draw(sheet.get_canvas_item(), f[1]))
		var hand := View.new()
		hand.sheet = sheet
		for i in TWELVE.size():
			var e: Array = TWELVE[i]
			var row := {"subject": e[0], "payload": e[1], "form": e[2], "trace": [Vector2.ZERO, Vector2.ONE]}
			var f := Rect2(18 + 474 * (i % 4), 19 + 354 * floori(i / 4.0), 450, 264)
			var below := Rect2(f.position.x + 6, f.end.y + 6, 438, 54)
			fields.append([f, below])
			hand._field = f
			hand._big_line(row)
			if covered:
				hand._label(str(i + 1), int(f.position.x) + 8, int(f.end.y) + 4, 428, 40, 28, Look.INK)
			else:
				hand._steps(row, below)
		sheet.queue_redraw()
		await shot("symbols" + ("_covered" if covered else ""), 6)
		hand.free()
		page.queue_free()


## The book of the hand alone, in a dark room: from the reader's side large and as small as in a duel, from aside, from the foe's side.
func _model() -> void:
	var world := Node3D.new()
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("141826")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("3a4468")
	env.environment.ambient_light_energy = 0.8
	env.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(env)
	var moon := DirectionalLight3D.new()
	moon.light_energy = 0.5
	moon.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(moon)
	var book := Model.new()
	world.add_child(book)
	var eye := Camera3D.new()
	eye.fov = 40
	world.add_child(eye)
	var deck := FOUR.map(func(r: Array) -> Dictionary: return {"name": SpellNames.render(Grammar.name_parts(r[0], r[1], r[2], false)),
		"a": String(Grammar.school(r[0]).symbol), "b": "" if r[1] == "" else String(Grammar.school(r[1]).symbol), "school_a": r[0], "school_b": r[1], "form": r[2]})
	for page in 4:
		book.show_spell(deck[page])
		book.set_ribbons(deck, page)
		for i in 20:
			book.tick(1.0 / 24.0)
		var from: Vector3 = [Vector3(-0.12, 0.02, 1.15), Vector3(-0.1, 0, 4.2), Vector3(-0.85, 0.35, 0.75), Vector3(0.4, 0.2, -1.2)][page]
		eye.look_at_from_position(from, Vector3(-0.12, 0, 0))
		await shot("model_%d" % page, 4)


func shot(key: String, settle := 3) -> void:
	for i in settle:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOT_DIR").path_join(key + ".png"))
	print("SHOT ", key, " ", Time.get_ticks_msec())


func _cost() -> void:
	await open(keys, View.SAYS)
	page_of(keys[1])
	for i in 30:
		await get_tree().process_frame
	var t := 0.0
	var worst := 0.0
	for i in 240:
		await get_tree().process_frame
		var ms := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var mine := Time.get_ticks_usec()
		view._process(1.0 / 60.0)
		var us := Time.get_ticks_usec() - mine
		t += us
		worst = maxf(worst, us)
		if i == 239:
			print("COST whole frame %.2f ms (the software picture is in it)" % ms)
	print("COST script of the open book: mean %.3f ms, worst %.3f ms a frame" % [t / 240000.0, worst / 1000.0])
	var s := Time.get_ticks_usec()
	page_of(keys[2])
	print("COST turning to another page %.2f ms, draw calls %d" % [(Time.get_ticks_usec() - s) / 1000.0,
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])


## The mouse goes to the small ribbon, puts it in, and comes back to rest. 24 frames a second.
func _film() -> void:
	await open([keys[0], keys[1]], View.SAYS)
	page_of(keys[2])
	view._running[2] = 3.0
	var hand := Pointer.new()
	add_child(hand)
	var k := view.sheet.scale
	var b := view.sheet.get_node("RibbonButton") as Button
	var goal: Vector2 = view.sheet.position + (b.position + b.size * Vector2(0.45, 0.62)) * k
	var start := Vector2(1180, 850)
	for i in 30:
		var u := smoothstep(0.0, 1.0, i / 24.0)
		hand.position = start.lerp(goal, u) + Vector2(0, -60) * sin(u * PI)
		if i == 20:
			b.mouse_entered.emit()
		await get_tree().process_frame
	hand.down = true
	hand.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	view._toggle()
	get_viewport().gui_release_focus()
	hand.down = false
	hand.queue_redraw()
	for i in 130:
		if i > 10:
			hand.position = goal.lerp(Vector2(1010, 930), smoothstep(0.0, 1.0, (i - 10) / 30.0))
		await get_tree().process_frame


## The stroke a page keeps: the spell's line, with a hand's small wobble over it.
static func trace(subject: String, payload: String, form: String, n: int) -> PackedVector2Array:
	var out := StrokeSynth.new(40 + n)._wobble(Look.Line.whole(Look.Line.parts(subject, payload, form)), 0.006)
	var st := Stroke.new()
	for i in out.size():
		st.add(out[i] * 200.0, i / 120.0)
	return Book.trace_of(st)


class Pointer extends Node2D:
	var down := false

	func _draw() -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 31), Vector2(7, 25), Vector2(12, 37), Vector2(17, 35), Vector2(12, 23), Vector2(22, 22)])
		if down:
			draw_arc(Vector2.ZERO, 17, 0, TAU, 32, Color(1, 0.85, 0.5, 0.8), 3.0, true)
		draw_colored_polygon(pts, Color("fff6df"))
		pts.append(pts[0])
		draw_polyline(pts, Color("241516"), 2.5, true)
