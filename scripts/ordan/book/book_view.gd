extends Control
## The same journal at the lectern and over a paused lab. Rows are spells that were really drawn; the line shown for each is the
## one the recognizer knows it by (spell_line.gd).
## It is no panel: this control lays the page out and hears the mouse and the keys; what one sees is the book itself (felt_spread.gd),
## a thing that lies in the world where `lay_on` puts it, or before the reader's eyes.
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
const Spread := preload("res://scripts/ordan/book/felt_spread.gd")
const Recipe := Spread.Recipe
const Line := Look.Line
const Ink := Look.Ink
const SIZE := Vector2(1440, 800)
const INK := Look.INK
const TEAL := Color("24484a")
const RUST := Color("7d2f1c")
const ROW_Y := 168                                 # the list: its first line and how far the lines stand apart
const ROW_H := 101
const TAB_W := 188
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
var _note: Label
var _ring := [Vector2(1080, 312), 0.94]            # the ring round a chapter's number or a medal: its middle and its size
var _rules: Array[Rect2] = []                      # thin lines under what is listed
var _field := Rect2()                              # the calm ground the open page's spell is drawn on
var _running: Array = []                           # [the line, its timeline, how long the needle has been under way, the needle]
var spread: Spread                                  # the book itself; null where nothing is drawn
var _port: SubViewport
var _place_at: Node3D
var _how := Transform3D.IDENTITY
const SHARP := 1.6


## Where the book lies: on `thing` (a lectern), its spine's middle and its leaves as `how` says; without it, in front of the camera.
func lay_on(thing: Node3D, how: Transform3D) -> void:
	_place_at = thing
	_how = how


## The book in its owner's own cloth.
func dress_as(w: Node) -> void:
	if spread != null and is_instance_valid(w):
		spread.book.dress_as(w)


func _ready() -> void:
	name = "Spellbook"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_title = load("res://art/fonts/Cinzel.ttf")
	sheet = Control.new()
	sheet.size = SIZE
	sheet.draw.connect(_paint)
	_port = SubViewport.new()
	_port.name = "Page"
	_port.size = Vector2i(Vector2(SIZE.x, SIZE.y + Spread.HEAD) * SHARP)
	_port.canvas_transform = Transform2D(0.0, Vector2(SHARP, SHARP), 0.0, Vector2(0, Spread.HEAD * SHARP))
	_port.transparent_bg = true
	_port.disable_3d = true
	_port.gui_embed_subwindows = true
	_port.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_port.add_child(sheet)
	add_child(_port)
	if DisplayServer.get_name() != "headless":
		spread = Spread.new()
		add_child(spread)
		spread.print_on(_port.get_texture())
		_settle()
	_reload()


func _settle() -> void:
	if is_instance_valid(_place_at):
		spread.global_transform = _place_at.global_transform * _how
		return
	var eye := get_viewport().get_camera_3d()
	if eye != null:          # (held up before his eyes, a little below them and leaning back)
		var far := 0.60 / tan(deg_to_rad(eye.fov) * 0.5) * 0.5
		spread.global_transform = eye.global_transform * Transform3D(Basis(Vector3.RIGHT, -0.16), Vector3(0.05, -0.015, -far - 0.02))


func _page_at(ev: InputEventMouse) -> Vector2:
	var eye := get_viewport().get_camera_3d()
	var at := spread.point(eye, ev.global_position) if spread != null and eye != null else Vector2.INF
	return Vector2(-500, -500) if at == Vector2.INF else at


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouse:
		var on := ev.duplicate() as InputEventMouse
		on.position = (_page_at(ev) + Vector2(0, Spread.HEAD)) * SHARP
		on.global_position = on.position
		if ev is InputEventMouseMotion:
			on.relative = ev.relative * SHARP
		_port.push_input(on, true)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _port.gui_get_hovered_control() is Button else CURSOR_ARROW
		accept_event()


## The keys belong to the page while it is open (what it does not use goes on to whoever opened it).
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouse or not is_visible_in_tree():
		return
	var writing := edit != null and is_instance_valid(edit) and edit.has_focus()
	var turns := ev.is_action("ui_focus_next") or ev.is_action("ui_focus_prev") or ev.is_action("ui_accept") or ev.is_action("ui_up") or ev.is_action("ui_down") \
		or ev.is_action("ui_left") or ev.is_action("ui_right")
	if not writing and not turns:
		return
	_port.push_input(ev.duplicate())
	if (writing and ev is InputEventKey and ev.keycode != KEY_ESCAPE) or _port.gui_get_focus_owner() != null:
		get_viewport().set_input_as_handled()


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
	_ring = [Vector2(1080, 320), 1.08]
	_field = Rect2()
	if spread != null:
		spread.clear()


## A needle goes along the big drawing as the wand does, and waits where the wand waits. Nothing else moves here.
func _process(dt: float) -> void:
	if spread == null:
		return
	if not is_instance_valid(_place_at):
		_settle()
	if _running.is_empty() or not is_instance_valid(_running[3]):
		return
	_running[2] += dt
	var now := Ink.light(_running[1], _running[2])
	(_running[3] as Node3D).visible = now.y > 0.4
	spread.needle(_running[0], _running[3], now.x, 0.5 + 0.5 * sin(_running[2] * 16.0))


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
	_head()
	for i in range(first, mini(first + PAGE, rows.size())):
		var r: Dictionary = rows[i]
		var y := ROW_Y + (i - first) * ROW_H
		var b := _button("", 67, y, 582, ROW_H - 9, _select.bind(i), false, i == active)
		b.name = "Row" + str(i)
		var title := Loc.t(String(r.subject).capitalize()) if primer else Book.title(r)
		var subtitle := Loc.t("Practice glyph") if primer else _formula(r)
		var filed := not primer and not Book.observations(r).is_empty()
		# (only what is out of the ordinary is said: a known spell needs no word for it)
		var said := ""
		if not primer:
			said = Loc.t("New glyph") if r.anew != "" else (Loc.t("Field notes") if filed else (Loc.t(STATE[r.state]) if r.state != "known" else ""))
		_label(title, 182, y + 9, 452 if said == "" else 308, 43, 29, INK, false, false)
		_label(subtitle, 182, y + 50, 430, 30, 21, TEAL, false, false)
		if said != "":
			_label(said, 498, y + 14, 138, 33, 20, RUST, filed and r.anew == "")
		_small_line(r, Rect2(69, y + 3, 102, ROW_H - 15))
	if rows.size() > PAGE:
		var prev := _button(Loc.t("Previous"), 74, 695, 150, 46, _select.bind(first - PAGE))
		prev.disabled = first == 0
		_faint(prev)
		var nex := _button(Loc.t("Next"), 492, 695, 150, 46, _select.bind(first + PAGE))
		nex.disabled = first + PAGE >= rows.size()
		_faint(nex)
		_label(page_count(), 262, 695, 192, 46, 23, RUST)
	_award_button(_select.bind(active))
	var heading := Loc.t(String(row.subject).capitalize()) if primer else Book.title(row)
	_label(heading, 788, 46, 584, 60, 43 if heading.length() < 21 else 30, INK, true)
	var compare: bool = not primer and row.form in ["bolt", "beam"]
	if primer:
		_label(Loc.t("Start at the red dot"), 793, 105, 574, 38, 25, RUST)
	else:
		_told_apart(row, Rect2(793, 101 if compare else 105, 574, 38), 25)
	if compare:
		_label(EndingHelp.comparison(), 793, 136, 574, 27, 19, TEAL)
	var notes := [] if primer else Book.observations(row)
	var annotated := not notes.is_empty()
	var top := 172 if compare else 156
	_field = Rect2(806, top, 556, (372 if annotated else (414 if Scrolls.copied(row.subject) else 458)) - top)
	_big_line(row)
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
	_dress(b, "tab")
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
	_dress(_tab(0, Loc.t("Ink scrolls"), _open_scrolls), "tab", true)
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
	ink.lip = 2.5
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
	var line := StyleBoxEmpty.new()
	line.content_margin_left = 10.0
	edit.add_theme_stylebox_override("normal", line)
	edit.add_theme_stylebox_override("focus", line)
	_place(edit, 798, 606, 385, 49)
	if spread != null:          # (a line of stitches to write on)
		spread.stitches(Vector2(802, 652), 372)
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


## The same words as _formula, each in the colour its part of the line has.
func _told_apart(row: Dictionary, where: Rect2, px: int) -> void:
	var hues := [Recipe.dye(row.subject).darkened(0.24), Recipe.dye(row.payload).darkened(0.24), Recipe.WORD_OF_ENDING]
	var words := [[Loc.t(String(row.subject).capitalize()), hues[0]]]
	if row.payload != "":
		words.append_array([["  +  ", INK], [Loc.t(String(row.payload).capitalize()), hues[1]]])
	words.append_array([["    /    ", INK], [EndingHelp.form_name(row.form), hues[2]]])
	var face := HubFonts.face(true)
	var wide := func(size_: int) -> float:
		return words.reduce(func(sum: float, w: Array) -> float: return sum + face.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x, 0.0)
	while px > 15 and wide.call(px) > where.size.x:
		px -= 1
	var x: float = where.get_center().x - wide.call(px) * 0.5
	for w: Array in words:
		var n := face.get_string_size(w[0], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if w[0].strip_edges() != "":
			var l := _label(w[0], floori(x), int(where.position.y), ceili(n) + 2, int(where.size.y), px, w[1], false, false)
			l.add_theme_font_override("font", face)
			l.add_theme_font_size_override("font_size", px)
			l.clip_text = false
		x += n


func _formula(row: Dictionary) -> String:
	var line := Loc.t(String(row.subject).capitalize())
	if row.payload != "":
		line += "  +  " + Loc.t(String(row.payload).capitalize())
	return line + "    /    " + EndingHelp.form_name(row.form)


func _faint(b: Button) -> void:
	if b.disabled and b.has_meta("felt"):
		(b.get_meta("felt") as Node3D).visible = false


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
	b.pressed.connect(action)
	_place(b, x, y, w, h)
	_dress(b, "entry" if line == "" else ("brass" if dark else "slip"), selected)
	if line == "":
		_rules.append(Rect2(x + 14, y + h + 4, w - 28, 0))
		if spread != null:
			spread.stitches(Vector2(x + 14, y + h + 4), w - 28)
	return b


## What can be pressed is a piece of felt: it lifts under the mouse and gives under the finger. entry: a line of the list, felt only
## when it is the open one; slip: small things; brass: what the page wants you to do; tab: another part of the book; bare: none.
func _dress(b: Button, kind: String, chosen := false) -> void:
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	var word := {"tab": Color("fff0cf"), "brass": Color("3a1c0a")}.get(kind, INK) as Color
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, word)
	b.add_theme_color_override("font_disabled_color", Color(word, 0.35))
	if b.has_meta("felt"):
		var old: Variant = b.get_meta("felt")
		if is_instance_valid(old):
			old.queue_free()
	if spread == null or kind == "bare":
		return
	var felt: MeshInstance3D = spread.patch(Rect2(b.position, b.size).grow(3.0 if kind != "entry" else 0.0), kind)
	_moves(b, felt, kind == "entry" and not chosen)
	if chosen and kind == "tab":
		(felt.material_override as ShaderMaterial).set_shader_parameter("own_tint", Color(1.25, 1.25, 1.2))


func _moves(b: Button, felt: MeshInstance3D, shy := false) -> void:
	b.set_meta("felt", felt)
	felt.visible = not shy
	var flat := felt.position.z
	var go := func(up: float, light: float) -> void:
		if not is_instance_valid(felt):
			return
		if b.disabled:
			light = 1.0
			up = 0.0
		felt.visible = not shy or light > 1.0
		felt.position.z = flat + up * Spread.CELL
		(felt.material_override as ShaderMaterial).set_shader_parameter("own_tint", Color(light, light, light))
	for on: Signal in [b.mouse_entered, b.focus_entered]:
		on.connect(go.bind(0.5, 1.14))
	for off: Signal in [b.mouse_exited, b.focus_exited]:
		off.connect(go.bind(0.0, 1.0))
	b.button_down.connect(go.bind(-0.8, 1.05))
	b.button_up.connect(go.bind(0.5, 1.14))


func _parts(row: Dictionary) -> Array:
	if row.trace.size() < 2:          # (only seen, never caught: there is nothing to show)
		return []
	return Line.parts(row.subject, row.get("payload", ""), row.get("form", ""), row.get("inverse") == true)


func _small_line(row: Dictionary, where: Rect2) -> void:
	var parts := _parts(row)
	if not parts.is_empty() and spread != null:
		spread.sew(parts, Recipe.hues(row.subject, row.get("payload", "")), where.grow(-4.0), 6.0, 0.30, {"end": not primer, "red": primer})


## What has to be drawn, as large as the page allows: a brass button where one starts, signs, ending, each of its own felt; beside it
## the parts one by one, in order. A needle shows the way.
func _big_line(row: Dictionary) -> void:
	var parts := _parts(row)
	if parts.is_empty() or spread == null:
		return
	var hues := Recipe.hues(row.subject, row.get("payload", ""))
	var room := _field.grow_individual(-6.0, -12.0, -6.0, -8.0)
	if parts.size() > 1:
		room.size.x -= 128.0
		_steps(parts, hues, Rect2(room.end.x + 18.0, _field.position.y + 50.0, 104.0, _field.size.y - 62.0))
	var line := spread.sew(parts, hues, room, 7.6, Spread.FINE, {"end": not primer, "red": primer}, 330.0)
	if Look.still():
		return
	var n := spread.lay(Recipe.needle().mesh(Vector3.ZERO, Spread.CELL), room.get_center(), 0.5)
	_running = [line, Ink.timeline(line.parts), 0.0, n]


func _steps(parts: Array, hues: Array, where: Rect2) -> void:
	var high := where.size.y / 3.0
	for i in parts.size():
		var y := where.position.y + high * (i + (3 - parts.size()) * 0.5)
		_label(str(i + 1), int(where.position.x), int(y), 22, int(high), 21, INK, false, false)
		spread.sew([parts[i]], hues, Rect2(where.position.x + 24.0, y + 5.0, where.size.x - 24.0, high - 12.0), 5.4, 0.30,
			{"button": false, "end": parts[i].role == "ending"}, 74.0)


func _hold(node: Node) -> void:
	sheet.add_child(node)


## What the other parts of the book still print on the page: a medal's or a chapter's ring.
func _paint() -> void:
	if _field.has_area():
		return
	var ring := Look.picture("ring")
	var centre := Look.snap(_ring[0]) + Vector2(3, 3)
	sheet.draw_texture_rect(ring, Rect2(centre - ring.get_size() / 3.0, ring.get_size() / 1.5), false)
	if _show_seal:
		var marks := GlyphShapes.all_symbols()
		for i in marks.size():
			var spot := Look.snap(centre + Vector2.from_angle(i * TAU / marks.size() - PI * 0.5) * 104.0)
			sheet.draw_rect(Rect2(spot, Vector2(6, 6)), GlyphBank.color_of(marks[i]).lerp(INK, 0.35))
	elif _medal >= 0:
		for i in _medals.size():
			AwardInk.small(sheet, Look.snap(Vector2(86, 166 + i * 62)), _medals[i].earned)
