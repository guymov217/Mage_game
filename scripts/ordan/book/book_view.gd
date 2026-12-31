extends Control
## The same journal at the lectern and over a paused lab. Rows are actual strokes.
## The four examples on an empty page are a primer, never written to the save.
signal closed
signal practice(first_lesson: bool)
signal scroll_duel(school: String)
var in_course := false

const Book = preload("res://scripts/ordan/book/grimoire.gd")
const EndingHelp := preload("res://scripts/ordan/book/ending_help.gd")
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Contest := preload("res://scripts/ordan/book/scroll_duel.gd")
const Awards := preload("res://scripts/ordan/book/academy_awards.gd")
const AwardInk := preload("res://scripts/ordan/book/award_ink.gd")
const SIZE := Vector2(1440, 800)
const INK := Color("212d38")
const TEAL := Color("195354")
const RUST := Color("853927")
const RULE := Color("a9814d")
const PAPER := Color("f0e2bf")
const EXAMPLES := ["fire", "water", "earth", "air"]
const STATE := {"seen": "Seen", "tried": "Tried", "known": "Discovered"}
const PAGE := 5
const NOTES := {
	"icicle_pin": "The icicle held the cloth fast against a solid surface.",
	"leech_flow": "The vine drew blood from a wound that was already open.",
	"pulse_step": "The shock traveled through the water underfoot.",
}
const Exam = preload("res://scripts/ordan/hub/exam_board.gd")
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
var _show_seal := false
var _medals: Array[Dictionary] = []
var _medal := -1
var _return_page: Callable

var rows := []
var active := 0
var school := ""
var edit: LineEdit
var sheet: Control
var glyphs := []
var primer := false
var _title: Font
var _note: Label


func _ready() -> void:
	name = "Spellbook"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.018, 0.043, 0.077, 0.86)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = load("res://art/fonts/Cinzel.ttf")
	sheet = Control.new()
	sheet.size = SIZE
	sheet.draw.connect(_paint)
	add_child(sheet)
	resized.connect(_fit)
	_fit()
	_reload()


func _fit() -> void:
	var k := minf(size.x / 1600.0, size.y / 900.0)
	sheet.scale = Vector2(k, k)
	sheet.position = (size - SIZE * k) * 0.5


func _reload() -> void:
	rows = Book.entries()
	primer = rows.is_empty()
	if primer:
		for subject: String in EXAMPLES:
			var symbol: String = Grammar.school(subject).symbol
			rows.append({"subject": subject, "trace": GlyphBank.canonical_path(symbol), "state": "sample"})
	rows.map(_as_drawn_now)
	if school != "" and not primer:
		rows = rows.filter(func(row: Dictionary) -> bool: return row.subject == school)
	_select(0)


## A stroke kept from before its glyph was drawn anew gives way to today's glyph (Grimoire.redrawn).
func _as_drawn_now(row: Dictionary) -> Dictionary:
	row["anew"] = Book.redrawn(row)
	if row.anew != "":
		row.trace = GlyphBank.canonical_path(Grammar.school(row.anew).symbol)
	return row


func _select(index: int) -> void:
	_medal = -1
	_show_seal = false
	active = clampi(index, 0, rows.size() - 1)
	for child in sheet.get_children():
		child.hide()
		child.queue_free()
	edit = null
	glyphs.clear()
	var row: Dictionary = rows[active]
	var first := floori(float(active) / PAGE) * PAGE
	_label(Loc.t("The Spellbook"), 74, 42, 332, 68, 38, INK, true)
	_button(Loc.t("Ink scrolls"), 416, 55, 172, 44, _open_scrolls, true)
	var signed := Exam.graduated()
	_label(Loc.t("First lesson") if primer else Loc.t("Field notes"), 74, 113, 306 if signed else 574, 38, 26, RUST)
	if signed:
		_button(Loc.t("Academy seal"),389,111,246,39,_seal_page,true)
	if not primer:
		_button(Loc.t("All schools") if school != "" else Loc.t("Filter by school"), 72, 157, 211, 42, _filter)
		_label("%s   ·   %s   %d" % [Loc.t(String(row.subject).capitalize()), Loc.t("Pairings tried"),
			Book.count_for(row.subject)], 295, 156, 351, 43, 21, TEAL)
	else:
		_label(Loc.t("Choose a glyph to study its stroke."), 68, 154, 584, 44, 24, TEAL)
	for i in range(first, mini(first + PAGE, rows.size())):
		var r: Dictionary = rows[i]
		var y := 214 + (i - first) * 91
		var b := _button("", 67, y, 582, 82, _select.bind(i), false, i == active)
		b.name = "Row" + str(i)
		var title := Loc.t(String(r.subject).capitalize()) if primer else Book.title(r)
		var subtitle := Loc.t("Practice glyph") if primer else _formula(r)
		_label(title, 157, y + 3, 333, 43, 28, INK, false, false)
		_label(subtitle, 157, y + 43, 449, 32, 21, TEAL, false, false)
		if not primer:
			var filed := not Book.observations(r).is_empty()
			_label(Loc.t("New glyph") if r.anew != "" else (Loc.t("Field notes") if filed else Loc.t(STATE[r.state])), 500, y + 9, 136, 33, 20, RUST, filed and r.anew == "")
		_ink(r, Vector2(112, y + 40), 47)
	if rows.size() > PAGE:
		var prev := _button(Loc.t("Previous"), 67, 693, 116, 49, _select.bind(first - PAGE))
		prev.disabled = first == 0
		var nex := _button(Loc.t("Next"), 293, 693, 116, 49, _select.bind(first + PAGE))
		nex.disabled = first + PAGE >= rows.size()
		_label(page_count(), 187, 693, 102, 49, 23, RUST)
	_award_button(_select.bind(active))
	var heading := Loc.t(String(row.subject).capitalize()) if primer else Book.title(row)
	_label(heading, 788, 45, 584, 62, 42 if heading.length() < 21 else 29, INK, primer)
	var compare: bool = not primer and row.form in ["bolt", "beam"]
	_label(Loc.t("Start at the red dot") if primer else _formula(row), 793, 104 if compare else 111, 574, 42, 26, RUST)
	if compare:
		_label(EndingHelp.comparison(), 793, 146, 574, 29, 20, TEAL)
	var notes := [] if primer else Book.observations(row)
	var annotated := not notes.is_empty()
	_ink(row, Vector2(1080, 278 if annotated and compare else (270 if annotated else 322)), 99 if annotated and compare else (126 if annotated else 175))
	if annotated:
		var copied := Scrolls.copied(row.subject)
		_note = _label(Loc.t(NOTES[notes[0]]), 826, 380, 508, 56 if copied else 78, 23, RUST, false, true, true)
		_note.name = "Observation"
	if primer:
		_label(_primer_cue(row), 804, 475, 552, 117, 23, INK, false, true, true)
		_label(Loc.t("Every spell can be cast before it appears here."), 795, 601, 570, 62, 22, TEAL, false, true, true)
	else:
		_details(row)
	_button(Loc.t("Close the book") + "   [B]", 790, 693, 260, 50, closed.emit)
	if in_course:
		_button(Loc.t("Resume"), 1071, 693, 295, 50, closed.emit, true)
	else:
		_button(Loc.t("First lesson") if primer else Loc.t("Enter the lab"), 1071, 693, 295, 50, practice.emit.bind(primer), true)
	sheet.queue_redraw()



## Previous and Next change a spread of five notes. Selecting a row
## changes the right-hand page and leaves this counter alone.
func page_count() -> String:
	return "%d / %d" % [1+floori(float(active)/PAGE),ceili(float(rows.size())/PAGE)]


func _award_button(back: Callable) -> void:
	# The same footer slot on a primer, a full book, a scroll or a seal.
	var tab := _button(Loc.t("Achievements"),420,693,229,49,_open_awards.bind(back),true)
	tab.set_meta("medals",true)


func _open_awards(back: Callable) -> void:
	_return_page = back
	_medals = Awards.snapshot()
	var first := 0
	for i in _medals.size():
		if _medals[i].earned:
			first = i
			break
	_award_page(first)


func _back_from_awards() -> void:
	if not _return_page.is_valid():
		return
	_return_page.call()
	for child in sheet.get_children():
		if child is Button and child.visible and child.has_meta("medals"):
			child.grab_focus()
			break


func _award_page(index: int) -> void:
	_medal = index
	_show_seal = false
	for child in sheet.get_children():
		child.hide()
		child.queue_free()
	edit = null
	glyphs.clear()
	var count := 0
	_label(Loc.t("Achievements"),75,51,355,69,39,INK,true)
	for i in _medals.size():
		var item: Dictionary = _medals[i]
		count += int(item.earned)
		var y := 160+62*i
		var b := _button("",70,y,579,54,_award_page.bind(i),false,i==index)
		b.set_meta("medal",i)
		b.tooltip_text = item.title
		_label(item.title,144,y,365,54,24,INK,false,false)
		_label("%d / %d" % [item.count,item.total],520,y,108,54,22,TEAL if item.earned else RUST)
		if i==index:
			b.grab_focus()
	_label("%d / %d" % [count,_medals.size()],441,59,139,55,29,TEAL,true)
	var selected_row: Dictionary = _medals[index]
	_label(selected_row.title,788,54,584,61,40,INK,true)
	_label(Loc.t("Completed") if selected_row.earned else Loc.t("In progress"),790,117,580,39,24,TEAL if selected_row.earned else RUST)
	_label(selected_row.task,804,501,552,103,26,INK,false,true,true)
	_label("%d   /   %d" % [selected_row.count,selected_row.total],802,607,556,50,30,TEAL,true)
	_button(Loc.t("Close the book")+"   [B]",790,693,260,50,closed.emit)
	_button(Loc.t("Back"),1071,693,295,50,_back_from_awards,true)
	sheet.queue_redraw()


func _open_scrolls() -> void:
	var next := Scrolls.next_page()
	_scroll_page(next.x, next.y)


## Scroll deciphering, story bookmarks and the free bestiary route can
## diverge even on a new save. Never infer one from a different counter.
static func scroll_progress() -> Dictionary:
	var chapters := 0
	var beats := 0
	var pages := 0
	for i in Scrolls.PAGES.size():
		chapters += int(Scrolls.earned(i))
		beats += Course.bookmark(i)
		pages += Scrolls.PAGES[i].size()
	return {"decoded":Scrolls.record().size(),"pages":pages,"chapters":chapters,
			"beats":beats,"trials":Course.checkpoint(),"encounters":Course.route().size()}


func _scroll_page(chapter: int, slot: int, retry := false) -> void:
	_medal = -1
	_show_seal = false
	for child in sheet.get_children():
		child.hide()
		child.queue_free()
	edit = null
	glyphs.clear()
	var known := Scrolls.record()
	var totals := scroll_progress()
	_label(Loc.t("Ink scrolls"), 79, 49, 306, 61, 42, INK, true, false)
	_label(Loc.t("Deciphered") + "   %d / %d" % [totals.decoded, totals.pages], 386, 49, 257, 61, 24, TEAL)
	var story := Loc.t("Story stages") + "  %d/%d" % [totals.beats, Course.ROOMS.size()]
	var chapters := Loc.t("Chapters") + "  %d/%d" % [totals.chapters, Scrolls.PAGES.size()]
	var trials := Loc.t("Academy trials") + "  %d/%d" % [totals.trials, totals.encounters]
	_label(story + "    ·    " + chapters + "    ·    " + trials, 79, 106, 562, 56, 21, RUST, false, true, true)
	for i in Scrolls.PAGES.size():
		var y := 169 + i * 61
		var accessible := Scrolls.available(i)
		var count := 0
		for id: String in accessible:
			if known.has(id):
				count += 1
		var total := "%d / %d" % [count, Scrolls.PAGES[i].size()] if not accessible.is_empty() else "—"
		if not Scrolls.earned(i) and not accessible.is_empty():
			total = "+   " + total
		_button("", 70, y, 579, 53, _scroll_page.bind(i, 0), false, i == chapter)
		_label("%02d" % (i+1), 84, y, 45, 53, 22, RUST, true)
		_label(Loc.t(Course.TITLES[i]), 143, y, 385, 53, 24, INK, false, false)
		_label(total, 536, y, 99, 53, 23, TEAL)
	var group := Scrolls.available(chapter)
	if not group.is_empty():
		slot = clampi(slot, 0, group.size() - 1)
		var id: String = group[slot]
		var caption := Loc.t(id.capitalize()) if known.has(id) else Loc.t("Chapter %d") % (chapter + 1)
		if Scrolls.copied(id):
			caption = Loc.t("Copied from a rival") + "    ·    " + Loc.t(id.capitalize())
		elif not Scrolls.earned(chapter):
			var rank: String = Scrolls.prizes().find_key(id)
			caption = Loc.t(rank) + "    ·    " + caption
		_label(caption, 788, 49, 584, 62, 40, INK, true)
		var clue := Loc.t(Scrolls.CLUES[id])
		if Scrolls.returned(id):
			clue += "   ·   " + Loc.t("Bolt reflected!")
		_label(clue, 793, 109, 574, 43, 26, TEAL)
		var pad := Scrolls.new()
		_place(pad, 787, 154, 586, 336)
		pad.prepare(id)
		if not Scrolls.earned(chapter) and group.size() < Scrolls.PAGES[chapter].size():
			_label(Loc.t("Complete this chapter to open its scrolls."), 787, 652, 586, 38, 19, RUST)
		pad.finished.connect(func(ok: bool) -> void: _scroll_page(chapter, slot, not ok))
		var hand := Loc.t("right") if pad.pen == MOUSE_BUTTON_RIGHT else Loc.t("left")
		var help := Loc.t("Hold the %s mouse button and copy the glyph in one stroke.") % hand
		if retry:
			help = Loc.t("Try again") + "   ·   " + help
		elif known.has(id):
			help = Loc.t("Completed") + "    ·    " + Loc.t("Counter glyph") + "    " + Loc.t(String(Grammar.school(id).counter).capitalize())
		if known.has(id) and not scroll_duel.get_connections().is_empty():
			var challenge := _button(Loc.t("Duel with %s") % Loc.t(id.capitalize()), 73, 693, 330, 49, scroll_duel.emit.bind(id), true)
			challenge.set_meta("scroll_duel", id)
			if Contest.won(id):
				help = Loc.t("Scroll sealed") + "    ·    " + Loc.t("Counter glyph") + "    " + Loc.t(String(Grammar.school(id).counter).capitalize())
		_label(help, 803, 491, 554, 87, 23, RUST, false, true, true)
		for j in group.size():
			var symbol: String = group[j]
			var name_tag := Loc.t(symbol.capitalize()) if known.has(symbol) else "?"
			_button("%02d    %s" % [j+1, name_tag], 1080 - 94 * group.size() + 188*j, 600, 181, 51,
					_scroll_page.bind(chapter,j), j == slot)
	else:
		_label(Loc.t("Chapter %d") % (chapter+1), 797, 55, 566, 64, 39, INK, true)
		_label(Loc.t(Course.TITLES[chapter]), 798, 120, 564, 42, 24, TEAL)
		_label("%d / %d" % [Course.bookmark(chapter), Course.pages(chapter)], 935, 270, 290, 100, 52, RUST, true)
		_label(Loc.t("Complete this chapter to open its scrolls."), 803, 492, 554, 85, 25, INK, false, true, true)
		_label("F4    ·    " + Loc.t("Class journal"), 796, 598, 568, 54, 25, TEAL)
	_award_button(_scroll_page.bind(chapter, slot, retry))
	_button(Loc.t("Close the book") + "   [B]", 790, 693, 260, 50, closed.emit)
	_button(Loc.t("The Spellbook"), 1071, 693, 295, 50, _select.bind(active), true)
	sheet.queue_redraw()


func _primer_cue(row: Dictionary) -> String:
	var settings: Variant = Save.get_value("settings",{})
	var hand := Loc.t("right") if settings is Dictionary and settings.get("swap_buttons")==true else Loc.t("left")
	match row.subject:
		"air": return Loc.t("Trace a spiral. Release at the end for an Air Burst.")
		"earth": return Loc.t("Draw a square. Finish with a long horizontal line. Release, aim and click to place the Wall.")
		"fire": return Loc.t("Hold the %s mouse button. Draw an M from the lower left and release for a close Burst.") % hand
	return Loc.t("Hold the %s mouse button. Draw, flick up and left, then release. Aim and click.") % hand + "\n" + EndingHelp.comparison()


func _seal_page() -> void:
	if not Exam.graduated():
		return
	_medal = -1
	_show_seal = true
	for child in sheet.get_children():
		child.hide()
		child.queue_free()
	edit = null
	glyphs.clear()
	_label(Loc.t("Academy seal"),74,55,574,80,45,INK,true)
	_label(Loc.t("Academy trials")+"    ·    8 / 8",74,135,574,46,25,TEAL)
	for i in Course.TITLES.size():
		var y := 193 + i*56
		_label("%02d" % (i+1),86,y,50,42,21,RUST,true)
		_label(Loc.t(Course.TITLES[i]),150,y,399,42,24,INK,false,false)
		_label("%d / %d" % [Course.bookmark(i),Course.pages(i)],550,y,85,42,21,TEAL)
	_label(Loc.t("Completed"),83,693,303,48,24,RUST,true)
	_award_button(_seal_page)
	_label(Loc.t("The Great Hall"),788,65,584,68,39,INK,true)
	_label(Loc.t("The last page is yours. The Rector awaits your next challenge."),805,513,550,90,23,TEAL,false,true,true)
	_label("F4    ·    R       "+Loc.t("Academy Rector"),792,611,576,46,25,RUST)
	_button(Loc.t("Close the book")+"   [B]",790,693,260,50,closed.emit)
	_button(Loc.t("The Spellbook"),1071,693,295,50,_select.bind(active),true)
	sheet.queue_redraw()


func _seal_ink(centre: Vector2) -> void:
	var marks := GlyphShapes.all_symbols().duplicate()
	marks.erase("infinity")
	for j in marks.size()+1:
		var middle := j==marks.size()
		var symbol: String = "infinity" if middle else marks[j]
		var point := centre if middle else centre+Vector2.from_angle(j*TAU/marks.size()-PI*0.5)*107.0
		var path := GlyphShapes.build(symbol)
		var bounds := Rect2(path[0],Vector2.ZERO)
		for p in path:
			bounds=bounds.expand(p)
		var trace := PackedVector2Array()
		var k := (112.0 if middle else 15.0)/maxf(0.01,maxf(bounds.size.x,bounds.size.y))
		for p in path:
			trace.append(point+(p-bounds.get_center())*k)
		sheet.draw_polyline(trace,RUST if middle else GlyphBank.color_of(symbol).lerp(INK,0.53),5.0 if middle else 2.0,true)
	for r in [76,81,126]:
		sheet.draw_arc(centre,r,0,TAU,144,RULE,1.6,true)


func _filter() -> void:
	school = rows[active].subject if school == "" else ""
	_reload()


func _details(row: Dictionary) -> void:
	if Scrolls.copied(row.subject):
		_label(Loc.t("Copied from a rival") + "    ·    " + Loc.t(String(row.subject).capitalize()), 793, 436 if not Book.observations(row).is_empty() else 421, 574, 36, 23, RUST, true)
	var known: bool = row.state == "known"
	var detail := Loc.t("Seen across the court. Try the drawing yourself.") if row.state == "seen" else Loc.t("Try again. A successful cast reveals the name and effect.")
	if row.anew != "":
		detail = Loc.t("This school's glyph is drawn anew. The old one is no longer read.")
	elif known:
		detail = "%s   ·   %s" % [Loc.t(String(row.surface).capitalize()), Book.effect(row)]
	_label(detail, 792, 473, 576, 76, 25, TEAL, false, true, true)
	_label("%s    /    %s   %d    /    %s   %d" % [Loc.t(STATE[row.state]), Loc.t("Attempts"), row.attempts,
		Loc.t("Successes"), row.hits], 795, 549, 570, 39, 22, INK)
	if not known:
		return
	edit = LineEdit.new()
	edit.name = "PersonalName"
	edit.text = row.alias
	edit.placeholder_text = Loc.t("Your name for this spell")
	edit.max_length = Book.MAX_ALIAS
	edit.add_theme_font_override("font", HubFonts.face())
	edit.add_theme_font_size_override("font_size", 23)
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_color_override("font_placeholder_color", Color(INK, 0.7))
	edit.add_theme_color_override("caret_color", RUST)
	edit.add_theme_stylebox_override("normal", _box(Color("f9f0d6"), RULE))
	edit.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, TEAL))
	_place(edit, 798, 606, 385, 49)
	edit.text_submitted.connect(_rename)
	_button(Loc.t("Rename"), 1197, 606, 166, 49, _rename)


func _rename(_typed := "") -> void:
	if Book.rename_spell(rows[active].key, edit.text):
		var key: String = rows[active].key
		for r: Dictionary in Book.entries():
			if r.key == key:
				rows[active] = _as_drawn_now(r)
				break
		_select(active)
	else:
		edit.select_all()
		edit.grab_focus()


func _formula(row: Dictionary) -> String:
	var line := Loc.t(String(row.subject).capitalize())
	if row.payload != "":
		line += "  +  " + Loc.t(String(row.payload).capitalize())
	return line + "    /    " + EndingHelp.form_name(row.form)


func _place(c: Control, x: int, y: int, w: int, h: int) -> void:
	sheet.add_child(c)
	c.position = Vector2(x, y)
	c.size = Vector2(w, h)


func _label(line: String, x: int, y: int, w: int, h: int, px: int, colour: Color,
		display := false, centre := true, wrap := false) -> Label:
	var l := Label.new()
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.text = line
	l.clip_text = true
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centre else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var face := _title if display and Loc.code() == "en" else HubFonts.face(px >= 25)
	l.add_theme_font_override("font", face)
	while px > 16:
		if wrap and face.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, px).y <= h:
			break
		if not wrap and face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= w:
			break
		px -= 1
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", colour)
	_place(l, x, y, w, h)
	# (the label sets its lines wider apart than the font measures them: what it cannot show whole is written smaller)
	while wrap and px > 14 and l.get_line_count() > l.get_visible_line_count():
		px -= 1
		l.add_theme_font_size_override("font_size", px)
	return l


func _box(bg: Color, edge: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_border_width_all(2)
	box.set_corner_radius_all(5)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	return box


func _button(line: String, x: int, y: int, w: int, h: int, action: Callable, dark := false, selected := false) -> Button:
	var b := Button.new()
	b.text = line
	b.clip_text = true
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", HubFonts.face(true))
	var px := 22
	while px > 15 and HubFonts.face(true).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 24:
		px -= 1
	b.add_theme_font_size_override("font_size", px)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, PAPER if dark else INK)
	b.add_theme_stylebox_override("normal", _box(TEAL if dark else Color(RULE, 0.21 if selected else 0.02), TEAL if selected else Color(RULE, 0.56)))
	b.add_theme_stylebox_override("hover", _box(INK if dark else Color(RULE, 0.22), RUST))
	b.add_theme_stylebox_override("pressed", _box(TEAL if dark else Color(RULE, 0.34), RULE))
	b.add_theme_stylebox_override("disabled", _box(Color.TRANSPARENT, Color.TRANSPARENT))
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.4))
	b.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, RUST))
	b.pressed.connect(action)
	_place(b, x, y, w, h)
	return b


func _ink(row: Dictionary, centre: Vector2, scale_px: float) -> void:
	var points := PackedVector2Array()
	for point in row.trace:
		var v: Vector2 = point if point is Vector2 else Vector2(point[0], point[1])
		points.append(centre + (v - Vector2.ONE * 0.5) * scale_px)
	if points.size() >= 2:
		glyphs.append([points, Caster.school_color(row.subject).lerp(INK, 0.46), scale_px > 60])


func _paint() -> void:
	var full := Rect2(Vector2.ZERO, SIZE)
	sheet.draw_style_box(_box(Color(0,0,0,0.34), Color.TRANSPARENT), Rect2(Vector2(-6, 3), SIZE + Vector2(12,12)))
	sheet.draw_style_box(_box(Color("552b25"), RULE), full)
	sheet.draw_style_box(_box(Color("824532"), Color("d3a866")), full.grow(-7))
	for i in 5:
		sheet.draw_rect(full.grow(-14 - i * 2), Color("ceb385") if i % 2 == 0 else RULE)
	sheet.draw_rect(full.grow(-23), PAPER)
	for i in 90:
		var c := Color("714429", 0.28 * pow(1.0 - i / 90.0, 3))
		for sign_x in [-1, 1]:
			sheet.draw_rect(Rect2(720 + sign_x * i, 23, 1, 754), c)
	for x in [360, 1080]:
		sheet.draw_rect(Rect2(x - 321, 35, 642, 727), Color(RULE, 0.62), false, 1.0)
		for y in [36, 761]:
			for s in [-1,1]:
				var p := Vector2(x + s * 320, y)
				var d := -1 if y > 400 else 1
				sheet.draw_polyline([p + Vector2(0, d * 28), p + Vector2(-s * 28, 0)], RULE, 2.0, true)
		sheet.draw_line(Vector2(x - 283, 678), Vector2(x + 283, 678), RULE, 1.0)
		for y in [35, 678, 761]:
			_star(Vector2(x, y), 9)
	# A ribbon, the compass on the right page and a small ink seal at the start.
	sheet.draw_colored_polygon([Vector2(599, 9), Vector2(633, 9), Vector2(633, 105), Vector2(616, 91), Vector2(599, 105)], RUST)
	_star(Vector2(616, 63), 11)
	# A learned technique shares the page with the actual stroke. Other
	# spreads hide the label before the next draw, even on the same frame.
	var annotated := is_instance_valid(_note) and _note.visible
	var centre := Vector2(1080, 322)
	if annotated:
		var band := Rect2(798, 380, 564, _note.size.y)
		sheet.draw_rect(band, Color(RULE, 0.09))
		for edge in [band.position.x + 14, band.end.x - 14]:
			_star(Vector2(edge, band.get_center().y), 9)
		sheet.draw_set_transform(Vector2(1080, 270) - centre * 0.69, 0.0, Vector2.ONE * 0.69)
	for radius in [138, 144]:
		sheet.draw_arc(centre, radius, 0, TAU, 144, Color(RULE, 0.73), 1.4, true)
	for i in 60:
		var v := Vector2.from_angle(TAU * i / 60.0)
		sheet.draw_line(centre + v * 132, centre + v * (145 if i % 5 == 0 else 137), RULE, 1.6, true)
		if i % 15 == 0:
			_star(centre + v * 144, 12)
	if annotated:
		sheet.draw_set_transform(Vector2.ZERO)
	if _show_seal:
		_seal_ink(centre)
	elif _medal>=0:
		AwardInk.paint(sheet,centre,_medals,_medal)
	for g: Array in glyphs:
		var pts: PackedVector2Array = g[0]
		var width := 7.0 if g[2] else 3.7
		sheet.draw_polyline(pts, g[1], width, true)
		sheet.draw_circle(pts[0], width * 1.5, PAPER)
		sheet.draw_circle(pts[0], width * 1.13, RUST)


func _star(p: Vector2, r: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p + Vector2.from_angle(i * TAU / 8.0) * (r if i % 2 == 0 else r * 0.35))
	sheet.draw_colored_polygon(points, RULE)
