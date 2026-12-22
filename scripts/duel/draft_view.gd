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
var arena := "courtyard"
var _party := false
var _ranked := false
var _arena_heading: Label
var _arena_hint: Label
var _arena_tabs: Control
var _arenas: Array[String] = []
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


static func arena_title(id: String) -> String:
	match id:
		"courtyard": return Loc.t("Courtyard")
		"library": return Loc.t("Great Library")
		"lake": return Loc.t("Frozen Lake")
		"alchemy_lab": return Loc.t("Alchemy Lab")
		"greenhouse": return Loc.t("Greenhouse")
		"graveyard": return Loc.t("Founders' Graveyard")
		"bell_market": return Loc.t("Bell Market")
	return ""


static func arena_hint(id: String) -> String:
	match id:
		"bell_market": return Loc.t("Strike bells to launch rivals. Water silences them.")
		"library": return Loc.t("Hide behind the shelves. Press Shift to dodge across an aisle.")
		"lake": return Loc.t("Take cover behind pillars. Press Shift while moving to dodge.")
		"alchemy_lab": return Loc.t("Shoot flasks from cover. Ignite oil or spill acid.")
		"greenhouse": return Loc.t("Water grows cover. Fire burns it. Earth breaks the glass above.")
		"graveyard": return Loc.t("Fog hides trails beyond %d m. Strike graves to wake the dead.") % roundi(Tuning.f("relics.fog_m"))
	return ""


static func round_duration(party: bool) -> String:
	var seconds := Tuning.f("party.round_s" if party else "duel.round_s")
	return Loc.t("%d seconds per round") % roundi(seconds)


## Keep the authority's order. Never use a peer-supplied string as a label.
static func known_arenas(ids: Variant) -> Array[String]:
	var result: Array[String] = []
	if ids is Array or ids is PackedStringArray:
		for id in ids:
			if id is String and id not in result and not arena_title(id).is_empty():
				result.append(id)
	return result


static func open(parent: Node, slot: int, arena: String = "", party := false, ranked := false) -> Node:
	var draft: Variant = load("res://scripts/duel/draft_view.gd").new()
	draft.name = "SchoolDraft"
	draft.seat = slot
	draft._party = party
	draft._ranked = ranked
	if not arena_title(arena).is_empty():
		draft.arena = arena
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
	_arena_heading = _label(_heading(), 0, 87, 1600, 38, 23, BRASS)
	_arena_heading.name = "Arena"
	headline = _label(Loc.t("Ban one school"), 80, 149, 1440, 87, 60, PAPER)
	tip = _label(Loc.t("Both choices stay hidden until you lock in. The bans apply to both players for the entire match."), 120, 248, 1360, 54, 26, MUTED)
	_arena_hint = _label(arena_hint(arena), 80, 302, 1440, 36, 22, BRASS)
	_arena_hint.name = "ArenaHint"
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
	_label(Loc.t("Best of three") + "     /     " + round_duration(_party and not _ranked), 0, 794, 1600, 42, 22, MUTED)


func _heading() -> String:
	var mode := ""
	if _ranked:
		mode = Loc.t("Ranked duel")
	elif _party:
		mode = Loc.t("Party duel")
	var prefix := "O R D A N      /      "
	if not mode.is_empty():
		prefix += mode.to_upper() + "      /      "
	return prefix + arena_title(arena).to_upper()


## Local training only. A network draft has a fixed heading and no tabs.
func offer_arenas(choices: Array) -> void:
	if locked or _arena_tabs != null:
		return
	_arenas = known_arenas(choices)
	if _arenas.is_empty():
		return
	if arena not in _arenas:
		arena = _arenas[0]
		_arena_heading.text = _heading()
		_arena_hint.text = arena_hint(arena)
	if _arenas.size() == 1:
		return
	_arena_heading.hide()
	_arena_tabs = Control.new()
	_arena_tabs.name = "ArenaTabs"
	page.add_child(_arena_tabs)
	# The two arrow buttons need another 58 pixels on either end.
	var stride := mini(328, floori(1392.0 / _arenas.size()))
	var span := stride * _arenas.size()
	_arena_tabs.position = Vector2(800 - span * 0.5, 79)
	_arena_tabs.size = Vector2(span, 54)
	for i in _arenas.size():
		var id := _arenas[i]
		var button := _button(arena_title(id), i * stride + 6, 0, stride - 12, 54, _arena_tabs)
		button.name = id
		button.clip_text = true
		button.focus_mode = Control.FOCUS_NONE
		var px := HubFonts.size_for(24)
		while px > 15 and HubFonts.face(true).get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > stride - 32:
			px -= 1
		button.add_theme_font_size_override("font_size", px)
		# Undo any minimum width inherited from the button's initial 26 px face.
		button.size.x = stride - 12
		button.pressed.connect(_choose_arena.bind(i))
	for side in [-1, 1]:
		var arrow := _button("<" if side < 0 else ">", -58 if side < 0 else span + 4, 0, 54, 54, _arena_tabs)
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.pressed.connect(_step_arena.bind(side))
	_choose_arena(_arenas.find(arena))


func _step_arena(direction: int) -> void:
	_choose_arena(posmod(_arenas.find(arena) + direction, _arenas.size()))


func _choose_arena(index: int) -> void:
	if locked:
		return
	arena = _arenas[index]
	_arena_heading.text = _heading()
	_arena_hint.text = arena_hint(arena)
	for id in _arenas:
		var tab := _arena_tabs.get_node(id) as Button
		var active := id == arena
		tab.add_theme_stylebox_override("normal", _frame(SELECT if active else NIGHT, BRASS if active else FRAME))
		tab.add_theme_color_override("font_color", BRASS if active else MUTED)


func _lock() -> void:
	locked = true
	if _arena_tabs != null:
		_arena_tabs.hide()
		_arena_heading.show()
	for card in cards:
		card.disabled = true
	submit.hide()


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


func _button(title: String, x: int, y: int, w: int, h: int, container: Control = null) -> Button:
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
	(container if container != null else page).add_child(button)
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
	_lock()
	tip.text = Loc.t("Waiting for your opponent to lock in.")
	chosen.emit(selection)


func show_result(bans: Array) -> void:
	if not Rules.valid(bans):
		return
	_lock()
	revealed = true
	headline.text = Loc.t("Schools revealed")
	tip.text = Loc.t("Both players chose the same school. Only one school is banned.") if bans[0] == bans[1] else Loc.t("These two schools are out for this match.")
	status.text = "%s   /   %s                %s   /   %s" % [Loc.t("Your choice"), Loc.t(bans[seat].capitalize()),
		Loc.t("Opponent"), Loc.t(bans[1 - seat].capitalize())]
	for i in cards.size():
		cards[i].set_meta("picked", schools[i] in bans)
		cards[i].modulate.a = 1.0 if schools[i] in bans else 0.42
		cards[i].queue_redraw()


func _input(event: InputEvent) -> void:
	if locked or not event is InputEventKey or not event.pressed or event.echo:
		return
	var k: int = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if k >= KEY_1 and k <= KEY_7:
		select(k - KEY_1)
	elif _arena_tabs != null and k in [KEY_LEFT, KEY_RIGHT]:
		_step_arena(1 if k == KEY_RIGHT else -1)
	elif k in [KEY_ENTER, KEY_KP_ENTER] and selection != "":
		confirm()
	else:
		return
	get_viewport().set_input_as_handled()
