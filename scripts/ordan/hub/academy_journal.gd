extends "res://scripts/ordan/hub/lesson_panel.gd"
## The class journal (docs/tech/academy_guidance.md). The first page answers one question: what now. The chapters, the
## creature trials and the classes are a page each. Classes and trials are independent: a seal never locks or skips a
## fight. Every hotkey works on every page, but M is the map outside the classes page.
const Exam = preload("res://scripts/ordan/hub/exam_board.gd")
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
enum Page { NOW, STORY, TRIALS, CLASSES }
const PAGES := ["Now", "Chapters", "Creature trials", "Classes"]
const PLATE := Rect2(121,38,1158,736)
const LEFT := 157.0
const WIDE := 1086.0
const FOOT := 726.0
const NOW := Rect2(157,136,1086,262)
const STEP_KEYS := {"lesson": 'L', "chapter": 'F5', "rector": 'R', "trials": 'F3', "master": 'F7'}
const DOORS := ["story","garden","visitors","expert","sky","atlas","ink","moth","mirror","lecture"]
## Each chapter's own button and key.
const CHAPTER_IDS := [22,23,26,27,28,29,30,31]
const CHAPTER_KEYS := ['F5','Shift+F5','F8','F9','F10','F11','F12','Shift+F12']
# In reading order: Lio, the four tables, then the three special lessons.
const CLASS_ACTIONS := [50,0,1,2,3,33,34,35]
# Story actions keep their own IDs. Four independent tabs start at TAB_FIRST.
const TAB_FIRST := 60
var class_index := 0
var _pad := false
var page := Page.NOW
var activities: bool:
	get: return page == Page.TRIALS or page == Page.CLASSES
var spans: Array[Vector2i]
var cleared := 0
var selected := 0
var chapter := 0
var encounters: Array[String] = []
var ahead: Array[Dictionary] = []
var written: Array[Dictionary] = []
var total := 0


func _ready() -> void:
	super._ready()
	_pad = get_parent() is HubUI and (get_parent() as HubUI).pad
	spans = Course.chapters()
	cleared = Course.checkpoint()
	chapter = Course.resume_chapter()
	ahead = Path.ahead()
	written = Path.finished()
	total = ahead.size() + written.size()
	var words := CreatureDirector.Presentation.strings()
	var route := Course.route()
	for i in spans.size():
		var title := CreatureDirector.creature_name(route[spans[i].y-1])
		if i == 0:
			var first := CreatureDirector.creature_name(route[0])
			var second := CreatureDirector.creature_name(route[1])
			encounters.append(str(words.get(first,first))+"  +  "+str(words.get(second,second)))
		else:
			encounters.append(str(words.get(title,title)))
		if spans[i].x <= cleared:
			selected = i


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	if ev is InputEventJoypadButton or ev is InputEventKey or ev is InputEventMouseButton:
		var pad_event := ev is InputEventJoypadButton
		if _pad != pad_event:
			_pad = pad_event
			_hover = -1
			queue_redraw()
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.shift_pressed:
		if ev.physical_keycode==KEY_F12 or ev.keycode==KEY_F12:
			choose(31)
			return true
		if ev.physical_keycode==KEY_F5 or ev.keycode==KEY_F5:
			choose(23)
			return true
	if ev is InputEventJoypadButton and ev.pressed and not leaving:
		match ev.button_index:
			JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_DPAD_LEFT: turn(-1)
			JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_RIGHT: turn(1)
			JOY_BUTTON_DPAD_UP: move(-1)
			JOY_BUTTON_DPAD_DOWN: move(1)
			JOY_BUTTON_A: accept()
			JOY_BUTTON_X: choose(46)
			_: return super.handle_input(ev)
		return true
	return super.handle_input(ev)


func turn(by: int) -> void:
	page = posmod(page + by, PAGES.size()) as Page
	_hover = -1
	buttons.clear()
	Sfx.ui("tick",0.2)
	queue_redraw()


func move(by: int) -> void:
	if page == Page.TRIALS:
		choose(10 + clampi(selected + by, 0, spans.size() - 1))
	elif page == Page.STORY:
		chapter = clampi(chapter + by, 0, Course.TITLES.size() - 1)
		queue_redraw()
	elif page == Page.CLASSES:
		class_index = posmod(class_index + by, CLASS_ACTIONS.size())
		queue_redraw()


## Enter does the page's one main thing.
func accept() -> void:
	match page:
		Page.NOW: choose(45 if Path.enabled() else 46)
		Page.STORY: choose(chapter_id(chapter))
		Page.TRIALS: choose(20)
		Page.CLASSES: choose(CLASS_ACTIONS[class_index])


func key_press(key: Key) -> void:
	if key >= KEY_1 and key <= KEY_4:
		choose(key-KEY_1)
		return
	if key >= KEY_KP_1 and key <= KEY_KP_4:
		choose(key-KEY_KP_1)
		return
	match key:
		KEY_LEFT: turn(-1)
		KEY_RIGHT: turn(1)
		KEY_TAB: turn((Page.STORY if activities else Page.TRIALS) - page)
		KEY_UP: move(-1)
		KEY_DOWN: move(1)
		KEY_ENTER, KEY_KP_ENTER: accept()
		KEY_F3: leave("trial")
		KEY_F5: choose(22)
		KEY_F6: choose(24)
		KEY_F7: choose(25)
		KEY_F8: choose(26)
		KEY_F9: choose(27)
		KEY_F10: choose(28)
		KEY_F11: choose(29)
		KEY_F12: choose(30)
		KEY_R: choose(32)
		KEY_M: choose(33 if page == Page.CLASSES else 48)   # its own page names the masterclass; elsewhere M is the map
		KEY_V: choose(34)
		KEY_N: choose(35)
		KEY_J: choose(49)
		KEY_S: choose(50)
		KEY_G: choose(44)
		KEY_L: leave("lesson")


func choose(id: int) -> void:
	if id >= 0 and id < SUBJECTS.size():
		leave("track", id)
	elif id == 20:
		leave("trial", selected if cleared >= spans[selected].y else -1)
	elif id >= 22 and id < 22 + DOORS.size():
		leave(DOORS[id-22])
	elif id == 50 and page == Page.CLASSES:
		leave("storm_tutor")
	elif id == 33:
		leave("seminar")
	elif id == 34:
		leave("wind")
	elif id == 35:
		leave("koi")
	elif id == 32 and Exam.unlocked():
		leave("rector")
	elif id == 21:
		leave()
	elif id >= TAB_FIRST and id < TAB_FIRST + PAGES.size():
		turn(id - TAB_FIRST - page)
	elif id == 42:
		leave("track", -1)
	elif id == 43:
		leave("hide_guide")
	elif id == 44:
		Path.set_enabled(not Path.enabled())
		Sfx.ui("tick",0.25)
		queue_redraw()
	elif id == 49 and page == Page.STORY and not _available_margin().is_empty():
		leave("journal_glyph",chapter)
	elif id == 48:
		leave("map")
	elif id == 45:
		leave("lead")
	elif id == 46:
		_start_now()
	elif id == 47:
		choose(chapter_id(chapter))
	elif id >= 10 and id < 10+spans.size() and spans[id-10].x <= cleared:
		selected = id-10
		queue_redraw()


## The button of a chapter's row: the current one resumes the story. The first page has no door of its own once it is
## read (it opens again with the whole story), so its row is only a tick.
func chapter_id(i: int) -> int:
	if i == Course.resume_chapter():
		return CHAPTER_IDS[0]
	return CHAPTER_IDS[i] if i > 0 else -1


## Straight into the next step, for whoever would rather not walk there.
func _start_now() -> void:
	if ahead.is_empty():
		return
	match String(ahead[0].kind):
		"lesson": leave("lesson")
		"chapter": leave("story")
		"class": leave("track", int(ahead[0].subject))
		"rector": leave("rector")
		"trials": leave("trial")
		"master": leave("expert")


# ================================================================================================ the pages

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("060817ad"))
	begin()
	plate(PLATE)
	for i in PAGES.size():
		var r := Rect2(LEFT+i*226,58,214,50)
		buttons[TAB_FIRST+i] = r
		if i == page:
			draw_rect(r,SURFACE)
			draw_rect(Rect2(r.position+Vector2(0,47),Vector2(r.size.x,3)),GOLD)
		line(Loc.t(PAGES[i]),r.position+Vector2(10,33),r.size.x-20,23,PAPER if i==page else (MINT if _hover==TAB_FIRST+i else DIM),i==page,true)
	if _pad:
		line('<',Vector2(125,91),28,24,MINT,true,true)
		line('>',Vector2(1050,91),28,24,MINT,true,true)
	button(21,Rect2(1083,58,160,50),('B   ' if _pad else 'Esc   ')+Loc.t("Back"))
	draw_line(Vector2(LEFT,122),Vector2(LEFT+WIDE,122),Color("6d5c42"),1.0)
	match page:
		Page.NOW: _now()
		Page.STORY: _story()
		Page.TRIALS: _trials()
		Page.CLASSES: _classes()


static func who_line(s: Dictionary) -> String:
	var parts: Array[String] = []
	for part: String in [String(s.who), String(s.place)]:
		if part != "":
			parts.append(Loc.t(part))
	return "   ·   ".join(parts)


func _star(at: Vector2, r: float, col: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.UP.rotated(TAU * i / 8.0) * (r if i % 2 == 0 else r * 0.34))
	draw_colored_polygon(points, col)


## A count at the right edge.
func _tally(s: String, y: float) -> void:
	var w := HubFonts.face(true).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 2.0
	line(s, Vector2(LEFT + WIDE - w, y), w + 2.0, 22, MINT, true)


func _check(at: Vector2) -> void:
	draw_polyline(PackedVector2Array([at+Vector2(-8,0),at+Vector2(-2,6),at+Vector2(9,-7)]),MINT,3.0,true)


func _now() -> void:
	draw_rect(NOW,SURFACE)
	draw_rect(Rect2(NOW.position,Vector2(5,NOW.size.y)),GOLD)
	var x := NOW.position.x + 124
	var w := NOW.size.x - 160
	_star(NOW.position+Vector2(66,82),36,GOLD)
	line(Loc.t("Now").to_upper(),Vector2(x,NOW.position.y+38),w,18,GOLD,true)
	if ahead.is_empty():
		line(Loc.t("Every page is written. The academy is yours."),Vector2(x,NOW.position.y+92),w,34,PAPER,true)
	else:
		var s := ahead[0]
		line(Loc.t(String(s.title)),Vector2(x,NOW.position.y+86),w,42,PAPER,true)
		line(who_line(s),Vector2(x,NOW.position.y+120),w,22,DIM)
		var ask := Path.ask(s)
		if ask != "":
			line(Loc.t(ask),Vector2(x,NOW.position.y+162),w,23,MINT)
		var guided := Path.enabled()
		var y := NOW.position.y+190
		if guided:
			button(45,Rect2(x,y,430,52),('A    ' if _pad else 'Enter    ')+Loc.t("Follow the compass"),true)
		if STEP_KEYS.has(s.kind):
			var cap := 'X' if _pad else str(STEP_KEYS[s.kind])
			if not guided:
				cap = 'A' if _pad else 'Enter'
			button(46,Rect2(x+(446 if guided else 0),y,300,52),cap+'    '+Loc.t("Start now"),not guided)
	var top := 442.0
	line(Loc.t("Up next").to_upper(),Vector2(LEFT,top),500,18,GOLD,true)
	for i in mini(3,maxi(0,ahead.size()-1)):
		var s := ahead[i+1]
		var y := top+44+i*64
		_star(Vector2(LEFT+18,y+6),11,Color("5f6d8a"))
		line(Loc.t(String(s.title)),Vector2(LEFT+46,y),460,24,PAPER)
		line(who_line(s),Vector2(LEFT+46,y+24),460,18,DIM)
	draw_line(Vector2(700,top-14),Vector2(700,690),SURFACE,2)
	line(Loc.t("Completed").to_upper(),Vector2(730,top),380,18,GOLD,true)
	_tally("%d / %d" % [written.size(),total],top)
	for i in total:
		draw_rect(Rect2(730+i*(513.0/total),top+16,513.0/total-5,7),MINT if i < written.size() else SURFACE)
	for i in mini(3,written.size()):
		var s := written[written.size()-1-i]
		_check(Vector2(743,top+62+i*42))
		line(Loc.t(String(s.title)),Vector2(766,top+69+i*42),470,22,DIM)
	button(48,Rect2(LEFT+WIDE-330,FOOT-36,330,42),'M    '+Loc.t("Academy map"))
	button(44,Rect2(LEFT,FOOT-36,330,42),'G    '+Loc.t("Guidance on" if Path.enabled() else "Guidance off"))


func _available_margin() -> String:
	if chapter == Course.resume_chapter() or Course.bookmark(chapter) > 0:
		return preload("res://scripts/ordan/hub/story_glyphs.gd").next_school(chapter)
	return ""


func _story() -> void:
	line(Loc.t("Story"),Vector2(LEFT,164),345,30,PAPER,true)
	var glyph := _available_margin()
	if not glyph.is_empty():
		button(49,Rect2(LEFT+368,131,350,45),'J    '+(Loc.t("Learn %s") % Loc.t(glyph.capitalize())))
	_tally("%d / %d" % [Course.story_completed(),Course.ROOMS.size()],162)
	var now := Course.resume_chapter()
	for i in Course.TITLES.size():
		var r := Rect2(LEFT,184+i*56,WIDE,50)
		var done := Course.bookmark(i) == Course.pages(i)
		var id := chapter_id(i)
		if id >= 0:
			buttons[id] = r
		if i == chapter or (id >= 0 and _hover == id):
			draw_rect(r,SURFACE)
		if i == chapter:
			draw_rect(Rect2(r.position,Vector2(4,r.size.y)),GOLD)
		var p := r.position
		if done:
			_check(p+Vector2(30,25))
		elif i == now:
			_star(p+Vector2(30,25),13,GOLD)
		line(Loc.t(Course.TITLES[i]),p+Vector2(60,33),420,24,MINT if done else PAPER,i==now)
		line(Path.who_at(int(Path.GIVERS[i])),p+Vector2(500,33),150,20,DIM)
		for step in Course.pages(i):
			draw_circle(p+Vector2(690+step*28,25),7,MINT if step < Course.bookmark(i) else Color("404d66"))
		line("" if id < 0 else (CHAPTER_KEYS[0] if i == now else CHAPTER_KEYS[i]),p+Vector2(WIDE-130,32),110,18,DIM)
	var x := LEFT
	if Exam.unlocked():
		button(32,Rect2(x,FOOT-72,330,54),'R    '+Loc.t("Academy Rector")+"    ·    "+Loc.t("Academy seal" if Exam.graduated() else "Duel"),not Exam.graduated())
		x += 346
	if not Exam.graduated():
		button(42,Rect2(x,FOOT-72,208,54),Loc.t("Track story"))
		x += 224
	if Path.enabled():
		button(43,Rect2(x,FOOT-72,196,54),Loc.t("Hide guide"))
	if chapter_id(chapter) >= 0:
		button(47,Rect2(LEFT+782,FOOT-72,304,54),('A    ' if _pad else 'Enter    ')+Loc.t("Start"),true)


func _trials() -> void:
	line(Loc.t("Creature trials"),Vector2(LEFT,164),600,30,PAPER,true)
	line(Loc.t("Optional"),Vector2(LEFT+620,164),300,20,DIM)
	_tally("%d / %d" % [cleared,spans[-1].y],162)
	for i in spans.size():
		var r := Rect2(LEFT,184+56*i,WIDE,50)
		var unlocked := cleared >= spans[i].x
		var complete := cleared >= spans[i].y
		if unlocked:
			buttons[10+i] = r
		if selected == i or _hover == 10+i:
			draw_rect(r, SURFACE)
		if selected == i:
			draw_rect(Rect2(r.position,Vector2(4,r.size.y)),GOLD)
		var c := MINT if complete else (PAPER if unlocked else Color("929fbb"))
		line(Loc.t("Chapter %d") % (i+1),r.position+Vector2(20,33),150,22,c,true)
		line(encounters[i],r.position+Vector2(190,33),620,22,c)
		for step in range(spans[i].x,spans[i].y):
			var point := r.position+Vector2(860+(step-spans[i].x)*28,25)
			draw_circle(point,7,MINT if step < cleared else (GOLD if step == cleared else Color("404d66")))
	var w := (WIDE-32)/3
	button(20,Rect2(LEFT,FOOT-72,w,54),('A    ' if _pad else 'Enter    ')+Loc.t("Replay chapter" if cleared >= spans[selected].y else "Start trial"),true)
	button(25,Rect2(LEFT+w+16,FOOT-72,w,54),'F7    '+Loc.t("Master trials")+"    %d/%d" % [Course.checkpoint(Course.MASTER),spans[-1].y])
	button(24,Rect2(LEFT+(w+16)*2,FOOT-72,w,54),'F6    '+Loc.t("Garden visitors"))


func _class_key(id: int, key: String) -> String:
	if _pad:
		return 'A    ' if CLASS_ACTIONS[class_index] == id else ""
	return key + '    '


func _classes() -> void:
	line(Loc.t("Four seals"),Vector2(LEFT,164),600,30,PAPER,true)
	line(Loc.t("Optional"),Vector2(LEFT+344,164),252,20,DIM)
	line(Loc.t("Find a class"),Vector2(LEFT,196),600,20,GOLD)
	if _pad:
		# Vertical arrows change the row. Left and right always turn pages.
		for sign_y in [-1,1]:
			var tip := Vector2(LEFT+635,166+sign_y*15)
			draw_polyline(PackedVector2Array([tip+Vector2(-7,-sign_y*7),tip,tip+Vector2(7,-sign_y*7)]),MINT,2.0,true)
	button(50,Rect2(LEFT+668,142,418,48),_class_key(50,'S')+Path.who_at(Path.LIO)+"   ·   "+Loc.t("Ask about the storm"))
	for i in SUBJECTS.size():
		var r := Rect2(LEFT+(i%2)*551,216+int(i/2.0)*104,535,90)
		button(i,r,"")
		seal(i,r.position+Vector2(56,45),29)
		line(_class_key(i,str(i+1))+Loc.t(Path.CLASS_NAMES[i]),r.position+Vector2(108,41),412,26,TINT[i],true)
		line(Path.who_at(i)+"   ·   "+Loc.t(FORMS[i].capitalize()),r.position+Vector2(108,69),400,19,DIM)
	draw_line(Vector2(LEFT,446),Vector2(LEFT+WIDE,446),SURFACE,2)
	var rows := [[33,'M',"Library masterclass"],[34,'V',"Storm masterclass"],[35,'N',"Golden koi"]]
	for i in rows.size():
		button(rows[i][0],Rect2(LEFT,472+i*66,WIDE,54),_class_key(rows[i][0],rows[i][1])+Loc.t(rows[i][2]))
	var focus: Rect2 = buttons[CLASS_ACTIONS[class_index]]
	draw_rect(focus,MINT,false,2.5,true)
