class_name HubUI
extends CanvasLayer
## What the academy shows on the screen (docs/style/hud_hub.md B1 "calm", B3, B6, B7, B8): nothing while nothing is needed.
##   prompt   the device's key cap and one verb beside what you can use ("[E] Open the book"), low and off the centre box
##   card     a plaque card: parchment on slate with a brass hairline, the Loc title and a line or two, in the lower left
##   book     the spellbook's open pages (a placeholder page until the book's own UI exists)
##   pause    the only flat menu: a dark scrim over the live world, a parchment column in the left third, brass focus
##   seal     the queue seal top-right: a wax disc with a ring of dots for the wait and the mode's mark, no words
##   fade     black, into and out of a duel
## Every node exists only while it is shown (B10). Every line goes through Loc.t() (i18n/catalog.json, test_loc).
## Sizes: data/tuning.json hub.* in px at 900 high, scaled to the window.

signal pause_action(id: String)

const PARCHMENT := Color(0.89, 0.83, 0.70)
const INK := Color(0.16, 0.12, 0.09)
const SLATE := Color(0.10, 0.11, 0.16, 0.92)
const BRASS := Color(0.86, 0.68, 0.36)
const WAX := Color(0.52, 0.12, 0.10)

var pad := false                 # the last input was a gamepad (the prompt shows its button)
var prompt: Control
var card: Control
var book: Control
var pause: Control
var seal: Control
var fade: ColorRect
var paused := false
var menu := "main"               # main, settings, language, forfeit
var items: Array = []            # [id, label] of the pause column
var _prompt_key := ""
var _card_key := ""
var _seal_k := 0.0
var _seal_found := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS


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
	var l := _label("A" if pad else key, Tuning.f("hub.prompt_px"), Color(1, 0.93, 0.8), true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.add_child(l)
	return cap


## Show the prompt for `verb` (a catalog key) with `key`, or hide it (verb "").
func show_prompt(verb: String, key := "E") -> void:
	var id := verb + "|" + key + "|" + str(pad) + "|" + Loc.code()
	if id == _prompt_key:
		return
	_prompt_key = id
	if prompt != null:
		prompt.queue_free()
		prompt = null
	if verb == "":
		return
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", int(10 * k()))
	row.add_child(key_cap(key))
	var l := _label(Loc.t(verb), Tuning.f("hub.prompt_px"), Color(1, 0.96, 0.88))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", int(5 * k()))
	row.add_child(l)
	add_child(row)
	prompt = row
	# Below the centre box (the middle 40%), a little right of the middle: beside the thing, never over the crosshair.
	await get_tree().process_frame
	if is_instance_valid(row):
		var vs := vsize()
		row.position = Vector2(vs.x * 0.5 - row.size.x * 0.5, vs.y * 0.72)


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

## The spellbook's open pages (placeholder until the book's own UI: the doc's pages, "?" entries and strokes).
func show_book(open: bool) -> void:
	if book != null:
		book.queue_free()
		book = null
	if not open:
		return
	var vs := vsize()
	var root := Control.new()
	root.size = vs
	add_child(root)
	book = root
	var spread := Vector2(minf(vs.x * 0.72, vs.y * 1.3), vs.y * 0.7)
	var origin := (vs - spread) * 0.5 + Vector2(0, vs.y * 0.02)
	var cover := ColorRect.new()
	cover.color = Color(0.22, 0.10, 0.08)
	cover.position = origin - Vector2(14, 14) * k()
	cover.size = spread + Vector2(28, 28) * k()
	root.add_child(cover)
	var texts := [
		["The Spellbook", "Every glyph you learn is written here: its strokes, its endings, and the spells you made with it."],
		["Your first page", "The book fills as you learn. Begin in the library's first lesson, then try what you learnt in the practice yard."],
	]
	for i in 2:
		var page := ColorRect.new()
		page.color = PARCHMENT.darkened(0.03 * float(i))
		page.position = origin + Vector2(spread.x * 0.5 * float(i), 0)
		page.size = Vector2(spread.x * 0.5, spread.y)
		root.add_child(page)
		var gutter := ColorRect.new()
		gutter.color = Color(0.45, 0.33, 0.2, 0.35)
		gutter.position = origin + Vector2(spread.x * 0.5 - 2.0 * k(), 0)
		gutter.size = Vector2(4.0 * k(), spread.y)
		root.add_child(gutter)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", int(14 * k()))
		col.position = page.position + Vector2(spread.x * 0.06, spread.y * 0.1)
		var w := spread.x * 0.5 - spread.x * 0.12
		col.add_child(_label(Loc.t(texts[i][0]), Tuning.f("hub.book_title_px"), INK, true, w))
		var rule := ColorRect.new()
		rule.color = Color(0.55, 0.13, 0.1, 0.8)
		rule.custom_minimum_size = Vector2(w * 0.3, maxf(1.0, 2.0 * k()))
		col.add_child(rule)
		col.add_child(_label(Loc.t(texts[i][1]), Tuning.f("hub.book_body_px"), Color(INK, 0.9), false, w))
		root.add_child(col)
	# The hint along the bottom: the device's close key.
	var hint := HBoxContainer.new()
	hint.add_theme_constant_override("separation", int(10 * k()))
	hint.add_child(key_cap("E"))
	var hl := _label(Loc.t("Close the book"), Tuning.f("hub.prompt_px"), Color(1, 0.95, 0.85))
	hint.add_child(hl)
	root.add_child(hint)
	root.modulate.a = 0.0
	root.create_tween().tween_property(root, "modulate:a", 1.0, 0.3)
	await get_tree().process_frame
	if is_instance_valid(hint):
		hint.position = Vector2(vs.x * 0.5 - hint.size.x * 0.5, origin.y + spread.y + 26.0 * k())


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

func fade_to(alpha: float, s: float) -> Tween:
	if fade == null:
		fade = ColorRect.new()
		fade.color = Color(0, 0, 0, 1.0 - alpha)
		fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade.size = vsize()
		add_child(fade)
		fade.color.a = 0.0 if alpha > 0.5 else 1.0
	var tw := create_tween()
	tw.tween_property(fade, "color:a", alpha, s)
	if alpha <= 0.0:
		tw.tween_callback(func() -> void:
			if fade != null:
				fade.queue_free()
				fade = null)
	return tw


# ================================================================================================ the pause overlay

## Open the pause overlay with `list` ([id, label (catalog key or a language's own name)]); `heading` (a catalog key):
## one line above the column (a question: "Leave the duel? It counts as a loss.").
func open_pause(list: Array, which := "main", heading := "") -> void:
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
	var colw := vs.x * 0.28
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
	var first: Button = null
	for it in list:
		var b := _menu_button(String(it[1]), String(it[0]), colw * 0.76)
		col.add_child(b)
		if first == null:
			first = b
	# The device's hints along the bottom.
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", int(12 * k()))
	for h in [["E" if not pad else "A", "Select"], ["Esc" if not pad else "B", "Back"]]:
		hints.add_child(key_cap(h[0]))
		hints.add_child(_label(Loc.t(h[1]), Tuning.f("hub.prompt_px"), INK))
	hints.position = Vector2(vs.x * 0.04 + colw * 0.12, vs.y * 0.9)
	root.add_child(hints)
	if first != null:
		first.grab_focus()


func _menu_button(label: String, id: String, w: float) -> Button:
	var b := Button.new()
	b.text = Loc.t(label) if not id.begins_with("lang:") else label
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(w, Tuning.f("hub.menu_px") * k() * 1.7)
	var code := id.trim_prefix("lang:") if id.begins_with("lang:") else Loc.code()
	b.add_theme_font_override("font", HubFonts.face(false, code))
	b.add_theme_font_size_override("font_size", HubFonts.size_for(Tuning.f("hub.menu_px") * k(), code))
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
	b.pressed.connect(func() -> void: pause_action.emit(id))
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


## Labels the UI holds now (tests: the calm hub has none).
func shown_count() -> int:
	var n := 0
	for c in get_children():
		if c != fade:
			n += 1
	return n
