extends Control
## The same journal at the lectern and over a paused lab. Rows are spells that were really drawn; the line shown for each is the
## one the recognizer knows it by (spell_line.gd).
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
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Line := Look.Line
const Ink := Look.Ink
const SIZE := Vector2(1440, 800)
const INK := Look.INK
const TEAL := Look.MIST
const RUST := Look.AMBER
const Light := Look.Light
const ROW_Y := 169                                 # the list: its first line and how far the lines stand apart
const ROW_H := 102
const TAB_W := 188
const NICHE := Rect2(810, 115, 540, 348)           # (its middle repeats every 90 and 84 units: book_look.gd)
const SMALL := Rect2(66, 0, 114, 90)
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
var primer := false
var _title: Font
var _desk: Control
var _note: Label
var _ring := [Vector2(1080, 284), 0.94]            # the middle of the niche: a medal, a chapter's number
var _headed := false
var _rules: Array[Rect2] = []                      # thin lines under what is listed
var _field := Rect2()                              # the great niche in which the open page's spell is lit
var _strip := Rect2()                              # the band under it: the same light, part by part
var _cards: Array[Rect2] = []                      # and the small ones in the list
var _running: Array = []                           # [the line, its timeline, how long the comet has been under way]


func _ready() -> void:
	name = "Spellbook"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The floor it lies on goes dark away from the lamp.
	var lamp := GradientTexture2D.new()
	lamp.gradient = Gradient.new()
	lamp.gradient.set_color(0, Color(0.03, 0.03, 0.09, 0.0))
	lamp.gradient.set_color(1, Color(0.018, 0.020, 0.060, 0.86))
	lamp.fill = GradientTexture2D.FILL_RADIAL
	lamp.fill_from = Vector2(0.42, 0.40)
	lamp.fill_to = Vector2(1.08, 0.92)
	lamp.width = 128
	lamp.height = 72
	var shade := TextureRect.new()
	shade.texture = lamp
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = MOUSE_FILTER_STOP
	_desk = Control.new()
	_desk.mouse_filter = MOUSE_FILTER_IGNORE
	_desk.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_desk.draw.connect(_paint_desk)
	add_child(_desk)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_title = load("res://art/fonts/Cinzel.ttf")
	sheet = Control.new()
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	_desk.queue_redraw()


func _paint_desk() -> void:
	var step := Look.DESK * sheet.scale
	var from := sheet.position + (SIZE * 0.5 - Look.DESK * 0.5) * sheet.scale
	var wood := Look.picture("desk")
	for x in range(-2, 3):
		for y in range(-1, 2):
			var r := Rect2(from + Vector2(x, y) * step, step)
			if r.intersects(Rect2(Vector2.ZERO, size)):
				_desk.draw_texture_rect(wood, r, false)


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


func _clear() -> void:
	for child in sheet.get_children():
		if not child.has_meta("stays"):
			child.hide()
			child.queue_free()
	edit = null
	_rules.clear()
	_running.clear()
	_headed = false
	_ring = [Vector2(1080, 284), 1.08]
	_field = NICHE
	_strip = Rect2()
	_cards.clear()


## A light runs along the big drawing as the wand does, and waits where the wand waits. Nothing else moves here.
func _process(dt: float) -> void:
	if _running.is_empty() or not is_instance_valid(_running[0]):
		return
	_running[2] += dt
	var line: MeshInstance2D = _running[0]
	var now := Ink.light(_running[1], _running[2])
	var mat := line.material as ShaderMaterial
	mat.set_shader_parameter("head", now.x)
	mat.set_shader_parameter("glow", now.y)


func _select(index: int) -> void:
	_medal = -1
	_show_seal = false
	active = clampi(index, 0, rows.size() - 1)
	_clear()
	var row: Dictionary = rows[active]
	var first := floori(float(active) / PAGE) * PAGE
	_tab(0, Loc.t("Ink scrolls"), _open_scrolls)
	if Exam.graduated():
		_tab(2, Loc.t("Academy seal"), _seal_page)
	_label(Loc.t("The Spellbook"), 74, 44, 568, 62, 44, INK, true)
	_headed = true
	_head()
	for i in range(first, mini(first + PAGE, rows.size())):
		var r: Dictionary = rows[i]
		var y := ROW_Y + (i - first) * ROW_H
		var b := _button("", 67, y, 582, ROW_H - 9, _select.bind(i), false, i == active)
		b.name = "Row" + str(i)
		Look.dress(b, "entry", i == active, 122.0)
		var title := Loc.t(String(r.subject).capitalize()) if primer else Book.title(r)
		var subtitle := Loc.t("Practice glyph") if primer else _formula(r)
		var filed := not primer and not Book.observations(r).is_empty()
		# (only what is out of the ordinary is said: a known spell needs no word for it)
		var said := ""
		if not primer:
			said = Loc.t("New glyph") if r.anew != "" else (Loc.t("Field notes") if filed else (Loc.t(STATE[r.state]) if r.state != "known" else ""))
		_label(title, 208, y + 9, 430 if said == "" else 286, 43, 29, INK, false, false)
		_label(subtitle, 208, y + 50, 424, 30, 21, TEAL, false, false)
		if said != "":
			_label(said, 498, y + 14, 138, 33, 20, RUST, filed and r.anew == "")
		_small_line(r, Rect2(SMALL.position.x, y, SMALL.size.x, SMALL.size.y))
	if rows.size() > PAGE:
		var prev := _button(Loc.t("Previous"), 74, 695, 150, 46, _select.bind(first - PAGE))
		prev.disabled = first == 0
		var nex := _button(Loc.t("Next"), 492, 695, 150, 46, _select.bind(first + PAGE))
		nex.disabled = first + PAGE >= rows.size()
		_label(page_count(), 262, 695, 192, 46, 23, RUST)
	_award_button(_select.bind(active))
	var heading := Loc.t(String(row.subject).capitalize()) if primer else Book.title(row)
	_label(heading, 788, 38, 584, 56, 43 if heading.length() < 21 else 30, INK, true)
	var compare: bool = not primer and row.form in ["bolt", "beam"]
	if primer:
		_label(Loc.t("Start at the golden star"), 793, 90, 574, 26, 20, RUST)
	elif compare:
		_label(EndingHelp.comparison(), 806, 90, 392, 24, 18, TEAL, false, false)
	var notes := [] if primer else Book.observations(row)
	var copied: bool = not primer and Scrolls.copied(row.subject)
	if not notes.is_empty() or copied:
		_field.size.y -= 84.0
	_big_line(row)
	if not notes.is_empty():
		_note = _label(Loc.t(NOTES[notes[0]]), 812, 386, 536, 46 if copied else 74, 22, RUST, false, true, true)
		_note.name = "Observation"
	if copied:
		_label(Loc.t("Copied from a rival") + "    ·    " + Loc.t(String(row.subject).capitalize()), 793, 432 if not notes.is_empty() else 406, 574, 32, 22, RUST, true)
	if primer:
		_label(_primer_cue(row), 804, 475, 552, 117, 23, INK, false, true, true)
		_label(Loc.t("Every spell can be cast before it appears here."), 795, 601, 570, 62, 22, TEAL, false, true, true)
	else:
		_strip = Rect2(810, 471, 540, 60)
		_steps(row, _strip)
		_details(row)
	_button(Loc.t("Close the book") + "   [B]", 790, 693, 260, 50, closed.emit)
	if in_course:
		_button(Loc.t("Resume"), 1071, 693, 295, 50, closed.emit, true)
	else:
		_button(Loc.t("First lesson") if primer else Loc.t("Enter the lab"), 1071, 693, 295, 50, practice.emit.bind(primer), true)
	sheet.queue_redraw()



## Under the title: whose page this is, and the sieve.
func _head() -> void:
	if primer:
		_label(Loc.t("Choose a glyph to study its stroke."), 74, 116, 568, 40, 24, TEAL)
		return
	if school != "":
		_label("%s   ·   %s   %d" % [Loc.t(school.capitalize()), Loc.t("Pairings tried"), Book.count_for(school)], 84, 118, 330, 40, 22, TEAL, false, false)
	else:
		_label(Loc.t("Field notes"), 84, 118, 330, 40, 24, RUST, false, false)
	_button(Loc.t("All schools") if school != "" else Loc.t("Filter by school"), 432, 118, 210, 40, _filter)


## Previous and Next change a spread of five notes. Selecting a row
## changes the right-hand page and leaves this counter alone.
func page_count() -> String:
	return "%d / %d" % [1+floori(float(active)/PAGE),ceili(float(rows.size())/PAGE)]


func _award_button(back: Callable) -> void:
	# The same tab on a primer, a full book, a scroll or a seal.
	_tab(1, Loc.t("Achievements"), _open_awards.bind(back)).set_meta("medals", true)


## The other parts of the book stand out over its head, as leather tabs.
func _tab(slot: int, line: String, action: Callable) -> Button:
	var b := _button(line, 88 + slot * (TAB_W + 8), -34, TAB_W, 54, action)
	Look.dress(b, "tab")
	return b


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
	_clear()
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
	var centre: Vector2 = Look.snap(_ring[0]) + Vector2(3, 3)
	_in_cells(Rect2(centre - Vector2(150, 150), Vector2(300, 318)), func(c: Control) -> void: AwardInk.paint(c, centre, _medals, index))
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
	_clear()
	var known := Scrolls.record()
	var totals := scroll_progress()
	_label(Loc.t("Ink scrolls"), 112, 47, 290, 61, 40, INK, true, false)
	_label(Loc.t("Deciphered") + "   %d / %d" % [totals.decoded, totals.pages], 404, 49, 196, 61, 23, TEAL)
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
	Look.dress(_tab(0, Loc.t("Ink scrolls"), _open_scrolls), "tab", true)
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
	_clear()
	_seal_ink()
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


## The last seal: infinity within a wreath, one cell in the colour of every sign there is.
func _seal_ink() -> void:
	var ink := Ink.new(11.0)
	var path := GlyphShapes.build("infinity")
	var out := PackedVector2Array()
	for p in path:
		out.append(_ring[0] + (p - Vector2(0.5, 0.5)) * 150.0)
	ink.stroke(out, RUST)
	_hold(Look.line(ink))


## What `paint` draws within `part` of the page, as cells: a picture with one pixel a cell, drawn once.
func _in_cells(part: Rect2, paint: Callable) -> void:
	var port := SubViewport.new()
	port.size = Vector2i((part.size / Look.CELL).ceil())
	port.transparent_bg = true
	port.disable_3d = true
	port.render_target_update_mode = SubViewport.UPDATE_ONCE
	port.canvas_transform = Transform2D(0.0, Vector2.ONE / Look.CELL, 0.0, -part.position / Look.CELL)
	var c := Control.new()
	c.draw.connect(paint.bind(c))
	port.add_child(c)
	var r := ColorRect.new()
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.position = part.position
	r.size = Vector2(port.size) * Look.CELL
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/cells_page.gdshader")
	mat.set_shader_parameter("grid", Vector2(port.size))
	r.add_child(port)
	_hold(r)
	mat.set_shader_parameter("cells", port.get_texture())
	r.material = mat


func _filter() -> void:
	school = rows[active].subject if school == "" else ""
	_reload()


func _details(row: Dictionary) -> void:
	var known: bool = row.state == "known"
	var detail := Loc.t("Seen across the court. Try the drawing yourself.") if row.state == "seen" else Loc.t("Try again. A successful cast reveals the name and effect.")
	if row.anew != "":
		detail = Loc.t("This school's glyph is drawn anew. The old one is no longer read.")
	elif known:
		detail = "%s   ·   %s" % [Loc.t(String(row.surface).capitalize()), Book.effect(row)]
	_label(detail, 800, 535, 560, 64, 23, INK, false, true, true)
	_label("%s    /    %s   %d    /    %s   %d" % [Loc.t(STATE[row.state]), Loc.t("Attempts"), row.attempts,
		Loc.t("Successes"), row.hits], 795, 599, 570, 28, 19, TEAL)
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
	var line := StyleBoxFlat.new()          # (a line to write on)
	line.bg_color = Color(0.055, 0.07, 0.16, 0.72)
	line.border_color = Color(Look.SEPIA, 0.9)
	line.border_width_bottom = 2
	line.content_margin_left = 10.0
	edit.add_theme_stylebox_override("normal", line)
	edit.add_theme_stylebox_override("focus", Look.skin("focus"))
	_place(edit, 804, 633, 379, 44)
	edit.text_submitted.connect(_rename)
	_button(Loc.t("Rename"), 1203, 633, 154, 44, _rename)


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
	l.add_theme_color_override("font_shadow_color", Color(0.03, 0.03, 0.09, 0.80))          # (cut into the stone: dark above, pale in it)
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 2)
	_place(l, x, y, w, h)
	# (the label sets its lines wider apart than the font measures them: what it cannot show whole is written smaller)
	while wrap and px > 14 and l.get_line_count() > l.get_visible_line_count():
		px -= 1
		l.add_theme_font_size_override("font_size", px)
	return l


func _button(line: String, x: int, y: int, w: int, h: int, action: Callable, dark := false, selected := false) -> Button:
	var b := Button.new()
	b.text = line
	b.clip_text = true
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_override("font", HubFonts.face(true))
	var px := 22
	while px > 15 and HubFonts.face(true).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - (52 if dark else 24):
		px -= 1
	b.add_theme_font_size_override("font_size", px)
	Look.dress(b, "entry" if line == "" else ("brass" if dark else "slip"), selected)
	if line == "":
		_rules.append(Rect2(x + 14, y + h + 4, w - 28, 0))
	b.pressed.connect(action)
	_place(b, x, y, w, h)
	return b


func _parts(row: Dictionary) -> Array:
	if row.trace.size() < 2:          # (only seen, never caught: there is nothing to show)
		return []
	return Line.parts(row.subject, row.get("payload", ""), row.get("form", ""), row.get("inverse") == true)


func _small_line(row: Dictionary, where: Rect2) -> void:
	_cards.append(where)
	var parts := _parts(row)
	if not parts.is_empty():
		_hold(Look.drawing(parts, where.grow_individual(-12.0, -11.0, -12.0, -12.0), 5.0, {"end": not primer, "star": 0.95, "chevrons": false,
			"halo": 0.75, "still": Look.still(), "ground": 0.0}, INF, where.grow(-6.0)))


## What has to be drawn, as light in the niche, as large as it allows: a gold star where the wand touches down, chevrons cut into the
## line the way the hand goes and a comet that runs it, and the ending as what it does: a spear of light, a held ring, sparks.
func _big_line(row: Dictionary) -> void:
	var parts := _parts(row)
	_running = []
	if parts.is_empty():
		return
	var inside := _field.grow_individual(-18.0, -18.0, -18.0, -24.0)
	var line := Look.drawing(parts, inside.grow_individual(-40.0, -12.0, -40.0, -12.0), 14.0, {"end": not primer, "still": Look.still()}, 330.0, inside)
	_hold(line)
	if not Look.still():
		_running = [line, Ink.timeline(line.get_meta("parts")), 0.0]


## The same light part by part, in order, each with its own word: what belongs to what, and what comes after what.
func _steps(row: Dictionary, where: Rect2) -> void:
	var items := []
	for id: String in [row.subject, row.get("payload", "")]:
		if id != "":
			items.append([Loc.t(id.capitalize()), Light.word(id)])
	items.append([EndingHelp.form_name(row.form), Color(Light.ENDING[0])])
	var parts := _parts(row)
	if not parts.is_empty() and parts.size() < items.size():          # (a Burst: nothing more is drawn, the hand lets go)
		parts = parts + [{"role": "ending", "school": "", "form": "", "points": PackedVector2Array([Vector2.ZERO, Vector2(0.01, 0)])}]
	var face := HubFonts.face(true)
	var px := 25
	var icon := 62.0
	var gap := 36.0
	var wide := func(size_: int) -> float:
		return items.reduce(func(sum: float, w: Array) -> float: return sum + face.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x, 0.0) + items.size() * icon + (items.size() - 1) * gap
	while px > 15 and wide.call(px) > where.size.x - 28.0:
		px -= 1
		gap = maxf(22.0, gap - 3.0)
		icon = maxf(50.0, icon - 2.0)
	var x: float = where.get_center().x - wide.call(px) * 0.5
	for i in items.size():
		if i > 0:
			var d := ColorRect.new()
			d.mouse_filter = MOUSE_FILTER_IGNORE
			d.color = Look.Cells.GOLD
			d.rotation = PI * 0.25
			_place(d, roundi(x - gap * 0.5), roundi(where.get_center().y) - 5, 7, 7)
		if i < parts.size():
			var room := Rect2(x, where.position.y + 8.0, icon - 10.0, where.size.y - 16.0)
			var let_go: bool = parts[i].role == "ending" and parts[i].form == ""
			_hold(Look.drawing([parts[i]], room, 4.6, {"star": 0.0, "end": parts[i].role == "ending", "chevrons": false, "halo": 0.5,
				"still": Look.still(), "ground": 0.0, "cell": 3.0 if let_go else 6.0}, 50.0))
		var n := face.get_string_size(items[i][0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var l := _label(items[i][0], floori(x + icon), int(where.position.y), ceili(n) + 3, int(where.size.y), px, items[i][1], false, false)
		l.add_theme_font_override("font", face)
		l.add_theme_font_size_override("font_size", px)
		l.clip_text = false
		x += icon + n + gap


func _hold(node: Node) -> void:
	sheet.add_child(node)


func _paint() -> void:
	sheet.draw_texture_rect(Look.picture("open_book"), Look.PLATE, false)
	if _headed:
		_ornament(358, 110, 36)
	else:
		for r in _rules:          # (a joint of the wall under what is listed)
			sheet.draw_rect(Rect2(r.position.x, Look.snap(Vector2(0, r.position.y)).y, r.size.x, 2), Color(Look.LINE, 0.8))
	var at := sheet.get_canvas_item()
	for r in _cards:
		Look.skin("card").draw(at, r)
	Look.skin("field").draw(at, _field)
	if _strip.has_area():
		Look.skin("strip").draw(at, _strip)
	if _medal < 0 and not _show_seal:
		return
	var centre := Look.snap(_ring[0]) + Vector2(3, 3)
	if _show_seal:
		var marks := GlyphShapes.all_symbols()
		for i in marks.size():
			var spot := Look.snap(centre + Vector2.from_angle(i * TAU / marks.size() - PI * 0.5) * 104.0)
			sheet.draw_rect(Rect2(spot, Vector2(6, 6)), Light.tone(Grammar.school_for_symbol(marks[i])))
	elif _medal >= 0:
		for i in _medals.size():
			AwardInk.small(sheet, Look.snap(Vector2(86, 166 + i * 62)), _medals[i].earned)


## A line of single cells with a small diamond in its middle.
func _ornament(x: int, y: int, cells: int) -> void:
	var at := Look.snap(Vector2(x, y))
	for i in range(3, cells):
		for side: float in [-1.0, 1.0]:
			sheet.draw_rect(Rect2(at + Vector2(side * i * 6.0 - 3.0, -3.0), Vector2(6, 6)), Look.LINE)
	for p: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		sheet.draw_rect(Rect2(at + Vector2(p) * 6.0 - Vector2(3, 3), Vector2(6, 6)), Look.Cells.GOLD_DARK if p != Vector2i.ZERO else Look.Cells.GOLD)
