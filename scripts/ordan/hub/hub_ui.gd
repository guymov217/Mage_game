class_name HubUI
extends CanvasLayer
## What the academy shows on the screen (docs/style/hud_hub.md B1 "calm", B3, B6, B7, B8): nothing while nothing is needed.
##   prompt   the device's key cap and one verb ("[E] Open the book") beside the person or the thing it belongs to
##   card     a plaque card: parchment on slate with a brass hairline, the Loc title and a line or two, in the lower left
##   book     the player's own spellbook
##   pause    the only flat menu: a dark scrim over the live world, a parchment column in the left third, brass focus
##   seal     the queue seal top-right: a wax disc with a ring of dots for the wait and the mode's mark, no words
##   fade     a travel illustration above both worlds
## Every node exists only while it is shown (B10). Every line goes through Loc.t() (i18n/catalog.json, test_loc).
## Sizes: data/tuning.json hub.* in px at 900 high, scaled to the window.

signal pause_action(id: String)

const Signs := preload("res://scripts/ordan/hub/hub_signs.gd")
const PARCHMENT := Color(0.89, 0.83, 0.70)
const INK := Color(0.16, 0.12, 0.09)
const SLATE := Color(0.10, 0.11, 0.16, 0.92)
const BRASS := Color(0.86, 0.68, 0.36)
const WAX := Color(0.52, 0.12, 0.10)

var pad := false:                # the last input was a gamepad (the prompt shows its button)
	set(value):
		if value == pad:
			return
		pad = value
		# A player can change devices while a conversation is already open.
		for panel in get_children():
			if panel is Control and panel.has_method("confirm_key"):
				panel.queue_redraw()
		if paused and is_instance_valid(pause):
			_device_hints(pause.get_node("PauseHints") as HBoxContainer)
var prompt: Control
var card: Control
var book: Control
var pause: Control
var seal: Control
const Travel := preload("res://scripts/ordan/hub/travel_screen.gd")
var fade: Travel
var paused := false
var menu := "main"               # main, settings, language, forfeit
var items: Array = []            # [id, label] of the pause column
var _prompt_key := ""
var _prompt_side := -1           # beside(): the side of the thing it is on now, and where it is on its way there
var _prompt_off := Vector2.INF
var _card_key := ""
var _seal_k := 0.0
var _seal_found := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().size_changed.connect(_resize_language_menu)


func _resize_language_menu() -> void:
	if paused and menu == "language" and is_instance_valid(pause) and pause.size != vsize():
		open_pause(items, menu, "", focused_id())


func k() -> float:
	var vs := get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1600, 900)
	return vs.y / 900.0


func vsize() -> Vector2:
	return get_viewport().get_visible_rect().size if get_viewport() != null else Vector2(1600, 900)


func _label(text: String, px: float, color: Color, bold := false, width := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	var f := HubFonts.face(bold, Loc.code())
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", HubFonts.size_for(px * k(), Loc.code()))
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", int(px * k() * (HubFonts.line_k(Loc.code()) - 1.0) + 2.0))
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
	return l


func _panel(bg: Color, border: Color, border_w: int, radius: int) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18.0 * k()
	sb.content_margin_right = 18.0 * k()
	sb.content_margin_top = 12.0 * k()
	sb.content_margin_bottom = 12.0 * k()
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = int(8 * k())
	p.add_theme_stylebox_override("panel", sb)
	return p


# ================================================================================================ the prompt

## The device's key cap: "E" / "F" on a keyboard, the A button's ring on a gamepad.
func key_cap(key: String) -> Control:
	var cap := _panel(Color(0.08, 0.08, 0.10, 0.85), BRASS, maxi(1, int(1.5 * k())), int(6 * k()) if not pad else int(16 * k()))
	var sb := cap.get_theme_stylebox("panel") as StyleBoxFlat
	sb.content_margin_left = 9.0 * k()
	sb.content_margin_right = 9.0 * k()
	sb.content_margin_top = 2.0 * k()
	sb.content_margin_bottom = 2.0 * k()
	var l := _label(key, Tuning.f("hub.prompt_px"), Color(1, 0.93, 0.8), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(l)
	return cap


## Show the prompt for `verb` (a catalog key) with `key`, or hide it (verb "").
## `sort`: the kind of thing it is (hub_signs.gd), said under it.
func show_prompt(verb: String, key := "E", who := "", sort := "") -> void:
	var id := sort + "|" + who + "|" + verb + "|" + key + "|" + str(pad) + "|" + Loc.code()
	if id == _prompt_key:
		return
	_prompt_key = id
	if prompt != null:
		prompt.queue_free()
		prompt = null
	_prompt_side = -1
	_prompt_off = Vector2.INF
	if verb == "":
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(10 * k()))
	row.add_child(key_cap("A" if pad else key))
	var l := _label((who + "   ·   " if who != "" else "") + Loc.t(verb), Tuning.f("hub.prompt_px"), Color(1, 0.96, 0.88))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", int(5 * k()))
	row.add_child(l)
	var display: Control = row
	if verb == "Open the book":
		display = _lectern(row)
	elif Signs.note(sort) != "":
		var under := _label(Signs.note(sort), Tuning.f("hub.prompt_px") * 0.72, Color(1.0, 0.78, 0.4) if sort == "story" else Color(0.78, 0.83, 0.92), sort == "story")
		under.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		under.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		under.add_theme_constant_override("outline_size", int(5 * k()))
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		display = VBoxContainer.new()
		display.add_child(row)
		display.add_child(under)
	# A quiet dark plate, no bigger than the words: they stand before lit windows, pale stone and passers-by.
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.03, 0.035, 0.07, Tuning.f("hub.prompt_plate_a"))
	plate.set_corner_radius_all(int(7 * k()))
	display.draw.connect(func() -> void:
		var box := Rect2(-_plate_pad(), display.size + 2.0 * _plate_pad())
		display.draw_style_box(plate, box)
		if _prompt_side >= 0:   # the plate's own corner points at whoever it belongs to
			var n := 8.0 * k()
			var mid := box.get_center()
			var at: Vector2 = [Vector2(box.position.x, mid.y), Vector2(box.end.x, mid.y), Vector2(mid.x, box.end.y)][_prompt_side]
			var out: Vector2 = [Vector2.LEFT, Vector2.RIGHT, Vector2.DOWN][_prompt_side]
			display.draw_colored_polygon([at + out.orthogonal() * n, at + out * n * 1.3, at - out.orthogonal() * n], plate.bg_color))
	display.modulate.a = 0.0      # until it is in its place: never a frame in the corner
	add_child(display)
	prompt = display
	# Low in the middle until place_prompt() says whose it is.
	await get_tree().process_frame
	if is_instance_valid(display):
		if _prompt_off == Vector2.INF:
			var vs := vsize()
			display.position = Vector2(vs.x * 0.5 - display.size.x * 0.5, vs.y * 0.72)
		display.modulate.a = 1.0


## How far the prompt's plate reaches past its words.
func _plate_pad() -> Vector2:
	return Vector2(9.0, 5.0) * k()


## Sets the prompt beside `item`, the person or the thing on the screen that it belongs to, clear of everything in `blocked`:
## the player's own body, everybody else, what somebody is saying, the compass. Asked every frame; it glides to its place.
func place_prompt(item: Rect2, blocked: Array[Rect2], dt: float) -> void:
	if prompt == null or not is_instance_valid(prompt):
		return
	var box := prompt.get_combined_minimum_size() + 2.0 * _plate_pad()
	var spot := beside(item, box, vsize(), blocked, Tuning.f("hub.prompt_gap_px") * k(), _prompt_side)
	if spot.side != _prompt_side:
		prompt.queue_redraw()
	_prompt_side = spot.side
	var off: Vector2 = spot.at + _plate_pad() - item.get_center()
	_prompt_off = off if _prompt_off == Vector2.INF else _prompt_off.lerp(off, 1.0 - exp(-dt / Tuning.f("hub.prompt_glide_s")))
	prompt.position = (item.get_center() + _prompt_off).round()


## Where a box of `size` stands beside `item`: {at, side: 0 right | 1 left | 2 above}. Each side moves out until it is clear of
## `blocked`; the nearest one wins, and the one it is on now (`was`) keeps it unless another is much nearer.
static func beside(item: Rect2, size: Vector2, view: Vector2, blocked: Array[Rect2], gap: float, was := -1) -> Dictionary:
	var room := Rect2(Vector2(gap, gap), (view - Vector2(gap, gap) * 2.0).max(size))
	var shoulder := clampf(item.position.y + item.size.y * 0.3 - size.y * 0.5, room.position.y, room.end.y - size.y)
	var starts := [Vector2(item.end.x + gap, shoulder), Vector2(item.position.x - gap - size.x, shoulder),
		Vector2(item.get_center().x - size.x * 0.5, item.position.y - gap - size.y)]
	var steps := [Vector2.RIGHT, Vector2.LEFT, Vector2.UP]
	var best := {"at": starts[0], "side": 0}
	var least := INF
	for side in 3:
		var at: Vector2 = starts[side]
		for turn in blocked.size():   # (pushed out of one it may land in another)
			for b in blocked:
				if b.has_area() and b.intersects(Rect2(at, size)):
					match side:
						0: at.x = b.end.x + gap
						1: at.x = b.position.x - gap - size.x
						2: at.y = b.position.y - gap - size.y
		var inside := at.clamp(room.position, room.end - size)
		var cost := at.distance_to(starts[side]) + 4.0 * at.distance_to(inside) + (0.0 if side < 2 else size.y * 2.0) - (size.y * 2.0 if side == was else 0.0)
		for b in blocked:
			cost += 0.05 * b.intersection(Rect2(inside, size)).get_area()
		if cost < least:
			least = cost
			best = {"at": inside, "side": side}
	return best


## The book clears the prompt on entry. On return, follow the same filtered
## page as Ink scrolls, even when a promotion opened just one stencil.
func _lectern(row: HBoxContainer) -> Control:
	var scrolls: Variant = load("res://scripts/ordan/book/ink_scrolls.gd")
	var page: Vector2i = scrolls.next_page()
	var group: Array = scrolls.available(page.x)
	if page.y < 0 or page.y >= group.size() or scrolls.record().has(group[page.y]):
		return row
	var clue: String = scrolls.CLUES[group[page.y]]
	# On a gamepad A opens this book and B closes it.
	var path := ("" if pad else "B  ›  ") + Loc.t("Ink scrolls") + "   ·   " + Loc.t(clue)
	var hint := _label(path, Tuning.f("hub.prompt_px"), Color(1, 0.86, 0.56), true, vsize().x * 0.4)
	hint.name = "InkHint"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	hint.add_theme_constant_override("outline_size", maxi(2, int(5 * k())))
	var column := VBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(row)
	column.add_child(hint)
	return column


# ================================================================================================ the plaque card

## A plaque card with `title` and `body` (catalog keys), or none (title "").
func show_card(title: String, body: String) -> void:
	var id := title + "|" + body + "|" + Loc.code()
	if id == _card_key:
		return
	_card_key = id
	if card != null:
		var old := card
		card = null
		var tw := old.create_tween()
		tw.tween_property(old, "modulate:a", 0.0, 0.2)
		tw.tween_callback(old.queue_free)
	if title == "" and body == "":
		return
	var vs := vsize()
	var outer := _panel(SLATE, BRASS, maxi(1, int(1.0 * k())), int(4 * k()))
	var inner := _panel(PARCHMENT, Color(0.55, 0.42, 0.25), maxi(1, int(1.0 * k())), int(2 * k()))
	(inner.get_theme_stylebox("panel") as StyleBoxFlat).shadow_size = 0
	outer.add_child(inner)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(6 * k()))
	inner.add_child(col)
	var w := Tuning.f("hub.card_width_em") * Tuning.f("hub.card_body_px") * k() * 0.62
	w = minf(w, vs.x * 0.3)
	if title != "":
		col.add_child(_label(Loc.t(title), Tuning.f("hub.card_title_px"), INK, true, w))
	if body != "":
		var rule := ColorRect.new()
		rule.color = Color(BRASS, 0.8)
		rule.custom_minimum_size = Vector2(w * 0.35, maxf(1.0, 1.0 * k()))
		if title != "":
			col.add_child(rule)
		col.add_child(_label(Loc.t(body), Tuning.f("hub.card_body_px"), Color(INK, 0.92), false, w))
	add_child(outer)
	card = outer
	outer.modulate.a = 0.0
	outer.position = Vector2(vs.x * 0.06, vs.y * 0.62 + 12.0 * k())
	var tw2 := outer.create_tween().set_parallel(true)
	tw2.tween_property(outer, "modulate:a", 1.0, 0.25)
	tw2.tween_property(outer, "position:y", vs.y * 0.62, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await get_tree().process_frame
	if is_instance_valid(outer):
		outer.position.y = minf(outer.position.y, vs.y * 0.94 - outer.size.y)


# ================================================================================================ the book

## `hub`: the academy, when it is the book of its lectern that opens.
func show_book(open: bool, in_course := false, hub: Node = null) -> void:
	if book != null:
		book.queue_free()
		book = null
	if open:
		book = load("res://scripts/ordan/book/book_view.gd").new()
		book.set("in_course",in_course)
		if hub != null and hub.book_open and hub.book_stand() != null:
			book.lay_on(hub.book_stand(), hub.BOOK_ON)
		add_child(book)


# ================================================================================================ the queue seal

## The queue seal top-right: `k_` of the wait (0..1, the dots), `found` (it glows); hidden when `on` is false.
func show_seal(on: bool, k_ := 0.0, found := false) -> void:
	if not on:
		if seal != null:
			seal.queue_free()
			seal = null
		return
	if seal == null:
		seal = Control.new()
		seal.draw.connect(_draw_seal)
		add_child(seal)
	var vs := vsize()
	var r := 34.0 * k()
	seal.position = Vector2(vs.x - r * 2.0 - 28.0 * k(), 28.0 * k())
	seal.size = Vector2(r * 2.0, r * 2.0)
	if absf(k_ - _seal_k) > 0.001 or found != _seal_found:
		_seal_k = k_
		_seal_found = found
		seal.queue_redraw()


func _draw_seal() -> void:
	var r := seal.size.x * 0.5
	var c := Vector2(r, r)
	if _seal_found:
		seal.draw_circle(c, r * 1.25, Color(1.0, 0.75, 0.4, 0.25))
	# The wax disc with a scalloped edge.
	var pts := PackedVector2Array()
	for i in 48:
		var a := float(i) * TAU / 48.0
		pts.append(c + Vector2(cos(a), sin(a)) * r * (0.86 + 0.04 * sin(a * 9.0)))
	seal.draw_colored_polygon(pts, WAX)
	seal.draw_circle(c, r * 0.62, WAX.darkened(0.25))
	# The mode's mark: two crossed wands.
	for s in [-1.0, 1.0]:
		var d := Vector2(0.62 * s, -0.78).normalized() * r * 0.42
		seal.draw_line(c - d, c + d, Color(0.95, 0.8, 0.55), 2.5 * k())
	# The ring of dots: the wait.
	var n := Tuning.i("hub.queue_cups")
	for i in n:
		var a := -PI * 0.5 + float(i) * TAU / float(n)
		var lit := float(i) < _seal_k * float(n)
		seal.draw_circle(c + Vector2(cos(a), sin(a)) * r * 0.75, 2.6 * k(), Color(1.0, 0.85, 0.5) if lit else Color(0.3, 0.08, 0.06))


# ================================================================================================ fade

func cover(destination: String, seconds: float) -> void:
	if DisplayServer.get_name() == "headless":
		await create_tween().set_ignore_time_scale(true).tween_interval(seconds).finished
		return
	fade = Travel.new()
	await fade.enter(self,destination,seconds)


func reveal(seconds: float) -> Tween:
	if is_instance_valid(fade):
		var current := fade
		fade = null
		return current.leave(seconds)
	var wait := create_tween().set_ignore_time_scale(true)
	wait.tween_interval(seconds)
	return wait


# ================================================================================================ the pause overlay

## Open the pause overlay with `list` ([id, label (catalog key or a language's own name)]); `heading` (a catalog key):
## one line above the column (a question: "Leave the duel? It counts as a loss.").
func open_pause(list: Array, which := "main", heading := "", focus_id := "") -> void:
	close_pause()
	paused = true
	menu = which
	items = list
	var vs := vsize()
	var root := Control.new()
	root.size = vs
	add_child(root)
	pause = root
	var scrim := ColorRect.new()
	scrim.color = Color(0, 0, 0, Tuning.f("hub.pause_scrim"))
	scrim.size = vs
	root.add_child(scrim)
	var colw := vs.x * (0.39 if which in ["settings","audio"] else 0.28)
	if which == "language":
		colw = minf(690.0 * k(), vs.x * 0.92)
		heading = "Language"
		if focus_id.is_empty():
			focus_id = "lang:" + Loc.code()
	var colbg := ColorRect.new()
	colbg.color = Color(PARCHMENT, 0.96)
	colbg.position = Vector2(vs.x * 0.04, 0)
	colbg.size = Vector2(colw, vs.y)
	root.add_child(colbg)
	for sx in [vs.x * 0.04, vs.x * 0.04 + colw]:
		var edge := ColorRect.new()
		edge.color = BRASS
		edge.position = Vector2(sx - 1.0, 0)
		edge.size = Vector2(maxf(1.0, 1.5 * k()), vs.y)
		root.add_child(edge)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(10 * k()))
	col.position = Vector2(vs.x * 0.04 + colw * 0.12, vs.y * 0.2)
	col.size = Vector2(colw * 0.76, 0)
	root.add_child(col)
	if heading != "":
		var hl := _label(Loc.t(heading), Tuning.f("hub.menu_px"), INK, true, colw * 0.76)
		col.add_child(hl)
	# Sixteen full-size rows ran past the footer. Keep Back below both
	# columns, with a clear downwards route from either last language.
	var languages: GridContainer
	var cell_w := colw * 0.76
	if which == "language":
		languages = GridContainer.new()
		languages.columns = 2
		var gap := roundi(32.0 * k())
		languages.add_theme_constant_override("h_separation", gap)
		languages.add_theme_constant_override("v_separation", int(10 * k()))
		cell_w = floorf((cell_w - gap) / languages.columns)
		col.add_child(languages)
	var first: Button = null
	var back: Button
	for it in list:
		var language := String(it[0]).begins_with("lang:")
		var b := _menu_button(String(it[1]), String(it[0]), cell_w if language else colw * 0.76, int(it[2]) if it.size()>2 and it[2] is int else -1, str(it[2]) if it.size()>2 and it[2] is String else "")
		if language:
			languages.add_child(b)
		else:
			col.add_child(b)
			if it[0] == "back":
				back = b
		if first == null or it[0] == focus_id:
			first = b
	if languages and back:
		_language_focus(languages, back)
	# The device's hints along the bottom.
	var hints := HBoxContainer.new()
	hints.name = "PauseHints"
	hints.add_theme_constant_override("separation", int(12 * k()))
	_device_hints(hints)
	hints.position = Vector2(vs.x * 0.04 + colw * 0.12, vs.y * 0.9)
	root.add_child(hints)
	if first != null:
		first.grab_focus()


# Automatic focus search can prefer the full-width Back button to a
# neighbouring language in the last row, especially before layout settles.
func _language_focus(grid: GridContainer, back: Button) -> void:
	var count := grid.get_child_count()
	for i in count:
		var item := grid.get_child(i) as Button
		item.focus_neighbor_left = item.get_path_to(grid.get_child(i - 1)) if i % 2 == 1 else NodePath(".")
		item.focus_neighbor_right = item.get_path_to(grid.get_child(i + 1)) if i % 2 == 0 and i + 1 < count else NodePath(".")
		item.focus_neighbor_top = item.get_path_to(grid.get_child(i - 2)) if i >= 2 else NodePath(".")
		item.focus_neighbor_bottom = item.get_path_to(grid.get_child(i + 2) if i + 2 < count else back)
		if i + 2 >= count:
			item.focus_entered.connect(_return_to_language.bind(back, item))


func _return_to_language(back: Button, item: Button) -> void:
	back.focus_neighbor_top = back.get_path_to(item)


func _device_hints(hints: HBoxContainer) -> void:
	for child in hints.get_children():
		hints.remove_child(child)
		child.queue_free()
	for h in [["A" if pad else "E", "Select"], ["B" if pad else "Esc", "Back"]]:
		hints.add_child(key_cap(h[0]))
		hints.add_child(_label(Loc.t(h[1]), Tuning.f("hub.prompt_px"), INK))


## Measure the localized line at its actual fitted font size. Keep the
## label and the value as "advance", but respect a press on the left
## chevron. The Button is still responsible for cancelling a drag out.
static func previous_arrow(button: Button) -> float:
	var font := button.get_theme_font("font")
	var px := button.get_theme_font_size("font_size")
	var before := button.text.left(button.text.rfind("<"))
	return font.get_string_size(before,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x + 0.5 * font.get_string_size("<",HORIZONTAL_ALIGNMENT_LEFT,-1,px).x


func _percent_input(event: InputEvent, button: Button, id: String) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var dx := absf(event.position.x-previous_arrow(button))
		button.set_meta("previous_step",dx <= 0.51*button.get_theme_font_size("font_size"))
		return
	if not (event is InputEventKey or event is InputEventJoypadButton):
		return
	button.set_meta("previous_step",false)
	var previous := event.is_action_pressed("ui_left")
	if previous or event.is_action_pressed("ui_right"):
		button.accept_event()
		pause_action.emit("previous:"+id if previous else id)


func _menu_button(label: String, id: String, w: float, percent := -1, choice := "") -> Button:
	var b := Button.new()
	b.text = Loc.t(label) if not id.begins_with("lang:") else label
	if id.begins_with("lang:"):
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		b.toggle_mode = true
		b.button_pressed = id == "lang:" + Loc.code()
		if b.button_pressed:
			# The wax diamond stays with the saved choice when focus moves.
			var mark := ColorRect.new()
			mark.name = "CurrentLanguage"
			mark.color = WAX
			mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mark.size = Vector2.ONE * 8.0 * k()
			mark.pivot_offset = mark.size * 0.5
			mark.rotation = PI * 0.25
			b.add_child(mark)
			mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT, Control.PRESET_MODE_KEEP_SIZE)
			mark.position.x -= 18.0 * k()
	if choice != "":
		b.text += "   ·   " + Loc.t(choice)
	if percent>=0:
		b.text += "   < %d%% >" % percent
		b.gui_input.connect(_percent_input.bind(b,id))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(w, Tuning.f("hub.menu_px") * k() * 1.7)
	var code := id.trim_prefix("lang:") if id.begins_with("lang:") else Loc.code()
	b.add_theme_font_override("font", HubFonts.face(false, code))
	var px := HubFonts.size_for(Tuning.f("hub.menu_px") * k(), code)
	var width := HubFonts.face(false,code).get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	b.add_theme_font_size_override("font_size",mini(px,maxi(10,floori(px*(w-10)/maxf(1.0,width)))))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, INK)
	var none := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("normal", none)
	b.add_theme_stylebox_override("pressed", none)
	b.add_theme_stylebox_override("hover", none)
	# Focus (and hover) is a brass underline.
	var line := StyleBoxFlat.new()
	line.bg_color = Color(0, 0, 0, 0)
	line.border_color = BRASS
	line.border_width_bottom = maxi(2, int(2.5 * k()))
	b.add_theme_stylebox_override("focus", line)
	b.mouse_entered.connect(b.grab_focus)
	b.pressed.connect(func() -> void:
		var go_back := bool(b.get_meta("previous_step",false))
		if go_back:
			b.remove_meta("previous_step")
		pause_action.emit("previous:"+id if go_back else id))
	b.set_meta("id", id)
	return b


func close_pause() -> void:
	if pause != null:
		pause.queue_free()
		pause = null
	paused = false


## The focused item's id (tests and probes).
func focused_id() -> String:
	var f := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	return String(f.get_meta("id", "")) if f != null else ""


## Labels the UI holds now (tests: the calm hub has none). The signs belong to the world: they hang over the things in it.
func shown_count() -> int:
	var n := 0
	for c in get_children():
		if c != fade and not c is Signs and (not c is CanvasItem or c.visible):
			n += 1
	return n
