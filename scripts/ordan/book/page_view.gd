extends "res://scripts/ordan/book/ribbon_view.gd"
## What stands on the open spellbook's pages, without drawing any of it as a panel: the letters go into a picture that lies on the
## paper, and everything else is told to the stage (book_stage.gd) as a list of things to be cut from cells: signs, boards, tabs,
## ribbons. The words, the rows, the buttons and their rules are those of book_view.gd and ribbon_view.gd.
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
const HEAD := 76.0                                 # (the tabs stand out over the page's head)
const PAPER_INK := Color("2a1620")
const QUIET := Color("4a2018")
signal filled
var solids: Array[Dictionary] = []                 # {kind, rect, node?, ..}: see book_stage.gd
var flats: Array[Rect2] = []                       # parts of the sheet that are painted straight on the paper
var sharp := 1.4                                   # pixels a page unit
var with_ribbons := true
var _told := false


func _ready() -> void:
	super()
	_desk.hide()
	for c in get_children():
		if c is TextureRect:
			c.hide()
			c.mouse_filter = MOUSE_FILTER_IGNORE
	_title = HubFonts.face(true)


func _fit() -> void:
	sheet.scale = Vector2(sharp, sharp)
	sheet.position = Vector2(0, HEAD * sharp)


func _head() -> void:
	if with_ribbons:
		super()
	else:
		_plain_head()


func _clear() -> void:
	super()
	solids.clear()
	flats.clear()
	_tell()


## Once everything of a page is there.
func _tell() -> void:
	if not _told:
		_told = true
		(func() -> void:
			_told = false
			filled.emit()).call_deferred()


func _solid(kind: String, rect: Rect2, more := {}) -> Dictionary:
	var s := {"kind": kind, "rect": rect}
	s.merge(more)
	solids.append(s)
	_tell()
	return s


func _paint() -> void:
	if _medal >= 0:
		for i in _medals.size():
			AwardInk.small(sheet, Look.snap(Vector2(86, 166 + i * 62)), _medals[i].earned)


func _process(_dt: float) -> void:
	pass


func _label(line: String, x: int, y: int, w: int, h: int, px: int, colour: Color, display := false, centre := true, wrap := false) -> Label:
	if colour == RUST or colour == TEAL:          # (one dark and one brown ink; what shines on these pages is paint)
		colour = QUIET
	elif colour == INK:
		colour = PAPER_INK
	if display and y == 46:          # (a spell's name keeps clear of its words' boards)
		y -= 9
	var l := super(line, x, y, w, h, px if px >= 25 else px + 2, colour, display, centre, wrap)
	var size_ := l.get_theme_font_size("font_size")
	var bold := HubFonts.face(true)          # (thin grey words do not belong on a painted board: all of them bold)
	while size_ > 14 and (bold.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, size_).y > h if wrap else bold.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x > w):
		size_ -= 1
	l.add_theme_font_override("font", bold)
	l.add_theme_font_size_override("font_size", size_)
	while wrap and size_ > 14 and l.get_line_count() > l.get_visible_line_count():
		size_ -= 1
		l.add_theme_font_size_override("font_size", size_)
	return l


func _fit_text(l: Label, line: String) -> void:          # (two short lines rather than one of tiny letters)
	l.text = line
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position.y -= 11.0
	l.size.y += 22.0
	l.add_theme_font_override("font", HubFonts.face(true))
	l.add_theme_font_size_override("font_size", 21)
	l.add_theme_constant_override("line_spacing", -3)


func _said(row: Dictionary) -> String:          # (where it was seen first says nothing to a reader)
	return Book.effect(row)


# ------------------------------------------------------------------------------------------------ what can be pressed

func _button(line: String, x: int, y: int, w: int, h: int, action: Callable, dark := false, selected := false) -> Button:
	var b := super(line, x, y, w, h, action, dark, selected)
	_rules.clear()
	_bare(b)
	if line == "":
		_solid("row", Rect2(x, y, w, h), {"node": b, "chosen": selected})
	else:
		_letters(b, Paint.INK if dark else Paint.CREAM)
		_solid("main" if dark else "board", Rect2(x, y, w, h), {"node": b})
	return b


static func _bare(b: Control) -> void:
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.set_border_width_all(3)
	ring.border_color = Paint.ARROW
	ring.anti_aliasing = false
	ring.set_expand_margin_all(2)
	b.add_theme_stylebox_override("focus", ring)


static func _letters(b: Button, c: Color) -> void:
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, c)
	b.add_theme_color_override("font_disabled_color", Color(QUIET, 0.55))
	for k in ["font_shadow_color", "font_outline_color"]:
		b.add_theme_color_override(k, Color(0, 0, 0, 0))


func _tab(slot: int, line: String, action: Callable) -> Button:
	var b := _button(line, 84 + slot * 196, -66, 186, 62, action)
	solids[-1].merge({"kind": "tab", "dye": "2b6a68"}, true)
	return b


# ------------------------------------------------------------------------------------------------ signs

func _small_line(row: Dictionary, where: Rect2) -> void:
	_solid("sign", where.grow_individual(-3, -2, 3, 0), {"parts": _parts(row), "subject": row.subject, "payload": row.get("payload", ""), "small": true, "end": not primer, "raised": row == rows[active]})


func _big_line(row: Dictionary) -> void:
	_field = Rect2(796, 142 if _field.position.y < 170 else 166, 572, 0)
	_field.size.y = (372 if not primer and not Book.observations(row).is_empty() else (408 if Scrolls.copied(row.subject) else 466)) - _field.position.y
	_solid("sign", _field, {"parts": _parts(row), "subject": row.subject, "payload": row.get("payload", ""), "small": false, "end": not primer})


## The spell's words, each on a small board of what its part of the emblem is made of: cream on the school's cloth, the second school's
## paint, and for the ending a brass signpost.
func _told_apart(row: Dictionary, where: Rect2, px: int) -> void:
	var tone := Paint.tones(row.payload)
	var words := [[Loc.t(String(row.subject).capitalize()), Paint.cloth(row.subject), "cloth"]]
	if row.payload != "":
		words.append([Loc.t(String(row.payload).capitalize()), tone.second, "tag"])
	words.append([EndingHelp.form_name(row.form), tone.ending, "post"])
	var face := HubFonts.face(true)
	px = mini(px, 25)
	var gap := 12.0
	var pads := 26.0 * words.size() + 18.0 + gap * (words.size() - 1)
	var wide := func(size_: int) -> float:
		return pads + words.reduce(func(sum: float, w: Array) -> float: return sum + face.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x, 0.0)
	while px > 15 and wide.call(px) > where.size.x:
		px -= 1
	where.position.y -= 5.0
	var x: float = where.get_center().x - wide.call(px) * 0.5
	for w: Array in words:
		var n := face.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 26.0
		_solid(w[2], Rect2(x, where.position.y, n + (18.0 if w[2] == "post" else 0.0), where.size.y), {"tone": w[1], "part": true})
		var l := _label(w[0], floori(x), int(where.position.y), ceili(n), int(where.size.y), px, Paint.CREAM if w[2] == "cloth" else PAPER_INK)
		l.add_theme_font_override("font", face)
		l.add_theme_font_size_override("font_size", px)
		l.clip_text = false
		x += n + gap


# ------------------------------------------------------------------------------------------------ ribbons

func _dress_edge() -> void:
	pass


func _select(index: int) -> void:
	if asking != "" and rows[clampi(index, 0, rows.size() - 1)].get("key") != asking:
		asking = ""
	_plain_select(index)
	if primer or not with_ribbons:
		return
	for i in LIMIT:
		var key: String = favourites[i] if i < favourites.size() else ""
		var r := _of(key) if key != "" else {}
		_solid("ribbon", Rect2(0, ROW_Y + i * ROW_H, 60, ROW_H - 9), {"signs": signs(r) if not r.is_empty() else [], "out": key != "" and rows[active].get("key") == key})
	if rows[active].state != "known":
		return
	var inside: bool = rows[active].key in favourites
	var line: String = says.no if asking != "" else (says.out if inside else says["in"])
	var b := _button(line, 1150, -66, 204, 62, _toggle)
	b.name = "RibbonButton"
	solids[-1].merge({"kind": "tab", "dye": Paint.cloth(rows[active].subject).to_html(false), "tail": true, "rect": Rect2(1150, -66, 222, 62)}, true)


## (book_view.gd's own _select: ribbon_view.gd hangs its flat ribbons round it)
func _plain_select(index: int) -> void:
	var was := says
	_flat_ribbons = false
	super._select(index)
	says = was


func _details(row: Dictionary) -> void:
	if asking == "" or row.key != asking:
		super(row)
		if edit != null:
			edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
			edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
			edit.add_theme_font_override("font", HubFonts.face(true))
			edit.add_theme_color_override("font_color", PAPER_INK)
			edit.add_theme_color_override("font_placeholder_color", Color(QUIET, 0.9))
			_solid("write", Rect2(edit.position, edit.size))
		return
	_label(says.full, 792, 480, 576, 38, 25, QUIET)
	for i in LIMIT:
		var r := _of(favourites[i])
		var x := 795 + 144 * i
		var b := _button(" ", x, 524, 138, 128, _swap.bind(i))
		b.name = "Out%d" % i
		solids[-1].merge({"kind": "loose", "signs": signs(r)}, true)
		_label(Book.title(r), x + 1, 599, 136, 52, 21, INK, false, true, true)
