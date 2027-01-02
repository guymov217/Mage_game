extends "res://scripts/ordan/book/ribbon_view.gd"
## What stands on the open spellbook's pages, without drawing any of it as a panel: the letters go into a picture that lies on the
## paper, and everything else is told to the stage (book_stage.gd) as a list of things to be cut from cells: signs, boards, tabs,
## ribbons. The words, the rows, the buttons and their rules are those of book_view.gd and ribbon_view.gd.
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
const Cloth := preload("res://scripts/ordan/book/spell_cloth.gd")
const HEAD := 76.0                                 # (the tabs stand out over the page's head)
const PAPER_INK := Color("2a1620")
const QUIET := Color("4a2018")
const LIST_Y := 132                                # the calm list: its first row and how far the rows stand apart
const LIST_H := 107
const SMALL_CELL := 0.00076                        # metres
const UNIT := 0.00056                              # (book_stage.gd, U)
const BIG := Rect2(806, 158, 549, 335)             # the open spell's cloth: 246 x 150 cells
const PAIR_W := 150.0
signal filled
var solids: Array[Dictionary] = []                 # {kind, rect, node?, ..}: see book_stage.gd
var flats: Array[Rect2] = []                       # parts of the sheet that are painted straight on the paper
var sharp := 1.4                                   # pixels a page unit
var with_ribbons := true
var _told := false


func _ready() -> void:
	_lines = Vector2(LIST_Y, LIST_H)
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
	if primer:
		_label(Loc.t("Choose a glyph to study its stroke."), 74, 98, 568, 32, 22, TEAL)


static func cells(size_: Vector2, cell: float) -> Vector2i:
	return Vector2i((size_ * UNIT / cell).round())


static func cloths(row: Dictionary) -> Array:
	if row.trace.size() < 2 and row.state != "known":          # (only seen, never caught: a bare cloth)
		return []
	return Paint.cloths(row.subject, row.get("payload", ""), row.get("form", ""), row.get("inverse") == true)


func _clear() -> void:
	for child in sheet.get_children():
		if not child.has_meta("stays"):          # (gone at the end of the frame: its name is free for its successor now)
			child.name = "Gone"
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


func _said(row: Dictionary) -> String:
	return Book.sentence(row)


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
	_solid("sign", where, {"cloths": cloths(row), "small": true, "raised": row == rows[active]})


## What the reader may turn to next, for the scissors: [cloths, the cloth's size, small].
func near() -> Array:
	var out := []
	if solids.any(func(s: Dictionary) -> bool: return s.kind == "sign" and not s.small):
		for i in [active + 1, active - 1]:
			if i >= 0 and i < rows.size():
				out.append([cloths(rows[i]), BIG.size, false])
		var first := floori(float(active) / PAGE) * PAGE + PAGE
		for i in range(first, mini(first + PAGE, rows.size())):
			out.append([cloths(rows[i]), Vector2(PAIR_W, LIST_H - 19), true])
	return out


func _big_line(row: Dictionary) -> void:
	_field = BIG
	_solid("sign", _field, {"cloths": cloths(row), "small": false})


## The spell's words, each on a small board over the cloth it belongs to, and the ending on a brass signpost beside its sign's.
func _told_apart(row: Dictionary, where: Rect2, px: int) -> void:
	var all := cloths(row)
	var seam := 0.0
	if all.size() > 1:
		seam = Cloth.prepare(all, "page", -1, cells(_field.size, 0.00125), {"cell": 0.00125}).seam * 0.00125 / UNIT
	var words := [[Loc.t(String(row.subject).capitalize()), Paint.cloth(row.subject), "cloth"]]
	if row.payload != "":
		words.append([Loc.t(String(row.payload).capitalize()), Paint.cloth(row.payload), "cloth"])
	words.append([EndingHelp.form_name(row.form), Paint.ARROW, "post"])
	var rooms := [Rect2(where.position, Vector2(seam, where.size.y))] if all.size() > 1 else []
	rooms.append(Rect2(where.position.x + seam, where.position.y, where.size.x - seam, where.size.y))
	_boards_over(rooms[0], words.slice(0, 1) if rooms.size() > 1 else words, px)
	if rooms.size() > 1:
		_boards_over(rooms[1], words.slice(1), px)


func _boards_over(where: Rect2, words: Array, px: int) -> void:
	var face := HubFonts.face(true)
	var gap := 12.0
	var pads := 26.0 * words.size() + gap * (words.size() - 1) + (18.0 if words[-1][2] == "post" else 0.0)
	var wide := func(size_: int) -> float:
		return pads + words.reduce(func(sum: float, w: Array) -> float: return sum + face.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x, 0.0)
	while px > 14 and wide.call(px) > where.size.x:
		px -= 1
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
	_renaming = false
	_medal = -1
	_show_seal = false
	active = clampi(index, 0, rows.size() - 1)
	_open_page()


## The calm page: on the left five spells, on the right one: its name, its words, its cloth and one sentence. Nothing else.
func _open_page() -> void:
	_clear()
	_headed = true
	var row: Dictionary = rows[active]
	var first := floori(float(active) / PAGE) * PAGE
	_tab(0, Loc.t("Ink scrolls"), _open_scrolls)
	_award_button(_select.bind(active))
	if Exam.graduated():
		_tab(2, Loc.t("Academy seal"), _seal_page)
	_label(Loc.t("The Spellbook") if school == "" else Loc.t(school.capitalize()), 74, 42, 568, 62, 44, INK, true)
	_head()
	for i in range(first, mini(first + PAGE, rows.size())):
		var r: Dictionary = rows[i]
		var y := LIST_Y + (i - first) * LIST_H
		var b := _button("", 62, y, 590, LIST_H - 7, _select.bind(i), false, i == active)
		b.name = "Row" + str(i)
		_small_line(r, Rect2(82, y + 6, PAIR_W, LIST_H - 19))
		var said := ""
		if not primer and (r.anew != "" or r.state != "known"):
			said = Loc.t("New glyph") if r.anew != "" else Loc.t(STATE[r.state])
		var x := 82 + int(PAIR_W) + 20
		_label(Loc.t(String(r.subject).capitalize()) if primer else Book.title(r), x, y + 11, 640 - x - (118 if said != "" else 0), 43, 29, INK, false, false)
		_label(Loc.t("Practice glyph") if primer else _formula(r), x, y + 54, 640 - x, 30, 21, TEAL, false, false)
		if said != "":
			_label(said, 526, y + 14, 114, 33, 20, RUST, false)
	if not primer:
		_button(Loc.t("All schools") if school != "" else Loc.t("Filter by school"), 74, 695, 206, 46, _filter)
	if rows.size() > PAGE:
		if first > 0:
			_button(Loc.t("Previous"), 294, 695, 118, 46, _select.bind(first - PAGE))
		_label(page_count(), 416, 695, 92, 46, 23, RUST)
		if first + PAGE < rows.size():
			_button(Loc.t("Next"), 512, 695, 130, 46, _select.bind(first + PAGE))
	_field = BIG
	_heading(row)
	if primer:
		_label(_primer_start(), 793, 110, 574, 38, 25, RUST)
	else:
		_told_apart(row, Rect2(_field.position.x, 113, _field.size.x, 36), 24)
	_big_line(row)
	if primer:
		_label(_primer_cue(row), 804, 510, 552, 100, 23, INK, false, true, true)
		_label(Loc.t("Every spell can be cast before it appears here."), 795, 618, 570, 58, 22, TEAL, false, true, true)
	else:
		_details(row)
	# (read in between, there is nowhere to go from the book but back: one board, not two that do the same)
	_button(Loc.t("Close the book") + "   [B]", 950 if in_course else 790, 693, 260, 50, closed.emit)
	if not in_course:
		_button(Loc.t("First lesson") if primer else Loc.t("Enter the lab"), 1071, 693, 295, 50, practice.emit.bind(primer), true)
	if not primer and with_ribbons:
		_hang_ribbons(row)
		_draggable()


## (the red dot of the old page is a brass nail here; the sentence that names it waits for its sixteen languages)
func _primer_start() -> String:
	return Loc.t("Practice glyph")


func _hang_ribbons(row: Dictionary) -> void:
	for i in LIMIT:
		var key: String = favourites[i] if i < favourites.size() else ""
		var r := _of(key) if key != "" else {}
		_solid("ribbon", Rect2(0, LIST_Y + i * LIST_H, 60, LIST_H - 7), {"cloths": cloths(r) if not r.is_empty() else [], "out": key != "" and row.get("key") == key})
	if row.state != "known":
		return
	var line: String = _say("no" if asking != "" else ("out" if row.key in favourites else "in"))
	var b := _button(line, 1150, -66, 204, 62, _toggle)
	b.name = "RibbonButton"
	solids[-1].merge({"kind": "tab", "dye": Paint.cloth(row.subject).to_html(false), "tail": true, "rect": Rect2(1150, -66, 222, 62)}, true)


# ------------------------------------------------------------------------------------------------ a name of one's own

var _renaming := false


## The spell's name, over the whole leaf in one line. Whoever presses it writes his own.
func _heading(row: Dictionary) -> void:
	var line := Loc.t(String(row.subject).capitalize()) if primer else Book.title(row)
	if primer or row.state != "known":
		_label(line, 788, 42, 584, 62, 44, INK, true)
		return
	if not _renaming:
		var b := _button(line, 788, 42, 584, 62, _write_name)
		b.name = "Title"
		solids[-1].kind = "title"
		_letters(b, PAPER_INK)
		var px := 44
		while px > 18 and HubFonts.face(true).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 560:
			px -= 1
		b.add_theme_font_size_override("font_size", px)
		return
	edit = LineEdit.new()
	edit.name = "PersonalName"
	edit.text = row.alias
	edit.placeholder_text = Loc.t("Your name for this spell")
	edit.max_length = Book.MAX_ALIAS
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for k in ["normal", "focus"]:
		edit.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	edit.add_theme_font_override("font", HubFonts.face(true))
	edit.add_theme_font_size_override("font_size", 32)
	edit.add_theme_color_override("font_color", PAPER_INK)
	edit.add_theme_color_override("font_placeholder_color", Color(QUIET, 0.9))
	edit.add_theme_color_override("caret_color", RUST)
	_place(edit, 838, 46, 484, 54)
	_solid("write", Rect2(edit.position, edit.size))
	edit.text_submitted.connect(_rename)
	edit.grab_focus.call_deferred()


func _write_name() -> void:
	_renaming = true
	_open_page()


func _rename(typed := "") -> void:
	_renaming = false
	super(typed)
	if edit != null and is_instance_valid(edit) and edit.visible:          # (not a name: he is still writing)
		_renaming = true


func _details(row: Dictionary) -> void:
	if asking != "" and row.key == asking:
		_label(_say("full"), 792, 500, 576, 38, 25, QUIET)
		for i in LIMIT:
			var r := _of(favourites[i])
			var x := 795 + 144 * i
			var b := _button(" ", x, 542, 138, 134, _swap.bind(i))
			b.name = "Out%d" % i
			solids[-1].merge({"kind": "loose", "cloths": cloths(r)}, true)
			_label(Book.title(r), x + 1, 617, 136, 54, 21, INK, false, true, true)
		return
	var line := ""
	if row.anew != "":
		line = Loc.t("This school's glyph is drawn anew. The old one is no longer read.")
	elif row.state == "seen":
		line = Loc.t("Seen across the court. Try the drawing yourself.")
	elif row.state == "tried":
		line = Loc.t("Try again. A successful cast reveals the name and effect.")
	else:
		line = _said(row)
	var notes := Book.observations(row)
	var copied := Scrolls.copied(row.subject)
	if line != "":
		_label(line, 812, 508, 536, 84, 26, PAPER_INK, false, true, true)
	if not notes.is_empty():
		_note = _label(Loc.t(NOTES[notes[0]]), 812, 598 if line != "" else 520, 536, 74, 24, RUST, false, true, true)
		_note.name = "Observation"
	elif copied:
		_label(Loc.t("Copied from a rival") + "    ·    " + Loc.t(String(row.subject).capitalize()), 793, 628, 574, 36, 22, RUST)
	elif row.key in favourites:          # (the first one's page says what ribbons are for, the others' how to order them)
		_label(_say("what" if row.key == favourites[0] else "order"), 793, 628, 574, 36, 22, RUST)
