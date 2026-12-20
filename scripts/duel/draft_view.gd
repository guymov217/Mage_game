extends CanvasLayer
## Both players study the same seven glyphs. Locking is deliberate, and final.
## The authority alone supplies the pair for the reveal.
signal chosen(school: String)

const Rules = preload("res://scripts/duel/duel_draft.gd")
const PAPER := Color("f4e8cf")
const BRASS := Color("e9bc75")
const MUTED := Color("aebac3")
const NIGHT := Color("101a2a")
const SELECT := Color("274755")
const FRAME := Color("495162")
const SIZE := Vector2(1600, 900)

var seat := 0
var selection := ""
var locked := false
var revealed := false
var cards := []
var schools := []
var headline: Label
var tip: Label
var status: Label
var submit: Button
var page: Control
var view: Control


static func open(parent: Node, slot: int) -> Node:
	var draft: Variant = load("res://scripts/duel/draft_view.gd").new()
	draft.name = "SchoolDraft"
	draft.seat = slot
	parent.add_child(draft)
	return draft


func _ready() -> void:
	layer = 119
	process_mode = Node.PROCESS_MODE_ALWAYS
	Loc.apply()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var backdrop := ColorRect.new()
	backdrop.color = NIGHT
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view = backdrop
	page = Control.new()
	view.add_child(page)
	page.size = SIZE
	page.draw.connect(_decoration)
	view.resized.connect(_fit)
	_fit()
	_label("O R D A N      /      " + Loc.t("Courtyard").to_upper(), 0, 87, 1600, 38, 23, BRASS)
	headline = _label(Loc.t("Ban one school"), 80, 149, 1440, 87, 60, PAPER)
	tip = _label(Loc.t("Both choices stay hidden until you lock in. The bans apply to both players for the entire match."), 120, 248, 1360, 54, 26, MUTED)
	schools = Rules.allowed([])
	for i in schools.size():
		var school: String = schools[i]
		var card := _button("", 106 + i * 201, 347, 182, 230)
		card.name = school
		card.draw.connect(_draw_card.bind(card, school, i))
		card.pressed.connect(select.bind(i))
		cards.append(card)
	status = _label(Loc.t("Select a glyph or press 1–7."), 105, 600, 1390, 67, 30, PAPER)
	submit = _button(Loc.t("Lock in") + "    [Enter]", 598, 701, 404, 66)
	submit.pressed.connect(confirm)
	submit.disabled = true
	_label(Loc.t("Best of three") + "     /     " + Loc.t("90 seconds per round"), 0, 794, 1600, 42, 22, MUTED)


func _fit() -> void:
	var k := minf(view.size.x / SIZE.x, view.size.y / SIZE.y)
	page.scale = Vector2(k, k)
	page.position = (view.size - SIZE * k) * 0.5


func _decoration() -> void:
	var centre := SIZE * 0.5
	for r in [581, 590, 615]:
		page.draw_arc(centre, r, 0, TAU, 180, Color(BRASS, 0.1), 1.4, true)
	for y in [59, 858]:
		page.draw_line(Vector2(102, y), Vector2(1498, y), Color(BRASS, 0.45), 1.5)
		page.draw_colored_polygon([Vector2(792, y), Vector2(800, y - 8), Vector2(808, y), Vector2(800, y + 8)], BRASS)


func _label(line: String, x: int, y: int, w: int, h: int, px: int, col: Color) -> Label:
	var l := Label.new()
	l.text = line
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var font := HubFonts.face(px >= 28)
	l.add_theme_font_override("font", font)
	while px > 17 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	page.add_child(l)
	l.position = Vector2(x,y)
	l.size = Vector2(w,h)
	return l


func _frame(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_corner_radius_all(9)
	s.set_border_width_all(2)
	return s


func _button(title: String, x: int, y: int, w: int, h: int) -> Button:
	var button := Button.new()
	button.text = title
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", HubFonts.face(true))
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_stylebox_override("normal", _frame(SELECT if title != "" else Color("1b283a"), BRASS if title != "" else FRAME))
	button.add_theme_stylebox_override("hover", _frame(SELECT, BRASS))
	button.add_theme_stylebox_override("pressed", _frame(NIGHT, PAPER))
	button.add_theme_stylebox_override("disabled", _frame(Color("172234"), FRAME))
	button.add_theme_stylebox_override("focus", _frame(Color.TRANSPARENT, BRASS))
	page.add_child(button)
	button.position = Vector2(x,y)
	button.size = Vector2(w,h)
	return button


func _draw_card(card: Button, school: String, index: int) -> void:
	var picked: bool = card.get_meta("picked", false) == true
	if picked:
		card.draw_style_box(_frame(SELECT, BRASS), Rect2(Vector2.ZERO, card.size))
	var symbol: String = Grammar.school(school).symbol
	var col := Caster.school_color(school).lightened(0.30)
	var pts := PackedVector2Array()
	for pos in GlyphBank.canonical_path(symbol):
		pts.append(Vector2(91, 105) + (pos - Vector2.ONE * 0.5) * 87)
	if pts.size() > 1:
		card.draw_polyline(pts, col, 6.0, true)
		card.draw_circle(pts[0], 6.0, PAPER)
	var badge := Loc.t("Banned") if revealed and picked else str(index + 1)
	card.draw_string(HubFonts.face(true), Vector2(0, 33), badge, HORIZONTAL_ALIGNMENT_CENTER, 182, 20, BRASS if picked else MUTED)
	var label := Loc.t(school.capitalize())
	var font := HubFonts.face(true)
	var px := 24
	while px > 15 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 170.0:
		px -= 1
	card.draw_string(font, Vector2(0, 198), label, HORIZONTAL_ALIGNMENT_CENTER, 182, px, PAPER)


func select(index: int) -> void:
	if locked or index < 0 or index >= schools.size():
		return
	selection = schools[index]
	for i in cards.size():
		cards[i].set_meta("picked", index == i)
		cards[i].queue_redraw()
	status.text = Loc.t("Your choice") + "    /    " + Loc.t(selection.capitalize())
	submit.disabled = false


func confirm() -> void:
	if selection.is_empty() or locked:
		return
	locked = true
	for card in cards:
		card.disabled = true
	submit.hide()
	tip.text = Loc.t("Waiting for your opponent to lock in.")
	chosen.emit(selection)


func show_result(bans: Array) -> void:
	if not Rules.valid(bans):
		return
	locked = true
	revealed = true
	headline.text = Loc.t("Schools revealed")
	tip.text = Loc.t("Both players chose the same school. Only one school is banned.") if bans[0] == bans[1] else Loc.t("These two schools are out for this match.")
	status.text = "%s   /   %s                %s   /   %s" % [Loc.t("Your choice"), Loc.t(bans[seat].capitalize()),
		Loc.t("Opponent"), Loc.t(bans[1 - seat].capitalize())]
	submit.hide()
	for i in cards.size():
		cards[i].disabled = true
		cards[i].set_meta("picked", schools[i] in bans)
		cards[i].modulate.a = 1.0 if schools[i] in bans else 0.42
		cards[i].queue_redraw()


func _input(event: InputEvent) -> void:
	if locked or not event is InputEventKey or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if k >= KEY_1 and k <= KEY_7:
		select(k - KEY_1)
	elif k in [KEY_ENTER, KEY_KP_ENTER] and selection != "":
		confirm()
	else:
		return
	get_viewport().set_input_as_handled()
