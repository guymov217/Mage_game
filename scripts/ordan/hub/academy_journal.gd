extends "res://scripts/ordan/hub/lesson_panel.gd"
## Classes and trials are independent. A seal never locks or skips a fight.
const Exam = preload("res://scripts/ordan/hub/exam_board.gd")
# Keep both full-size action buttons clear of the 34-step story strip.
const RECTOR := Rect2(155,564,447,52)
const TRIAL := Rect2(675,564,560,52)
const STORY_ROW := Rect2(155,624,1080,32)
var spans: Array[Vector2i]
var cleared := 0
var selected := 0
var encounters: Array[String] = []


func _ready() -> void:
	super._ready()
	spans = Course.chapters()
	cleared = Course.checkpoint()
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
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.shift_pressed:
		if ev.physical_keycode==KEY_F12 or ev.keycode==KEY_F12:
			choose(31)
			return true
		if ev.physical_keycode==KEY_F5 or ev.keycode==KEY_F5:
			choose(23)
			return true
	return super.handle_input(ev)


func key_press(key: Key) -> void:
	if key >= KEY_1 and key <= KEY_4:
		choose(key-KEY_1)
	elif key >= KEY_KP_1 and key <= KEY_KP_4:
		choose(key-KEY_KP_1)
	elif key in [KEY_UP,KEY_DOWN]:
		choose(10 + clampi(selected+(-1 if key==KEY_UP else 1),0,spans.size()-1))
	elif key == KEY_F5:
		choose(22)
	elif key == KEY_F8:
		choose(26)
	elif key == KEY_F9:
		choose(27)
	elif key == KEY_F12:
		choose(30)
	elif key == KEY_F11:
		choose(29)
	elif key == KEY_F10:
		choose(28)
	elif key == KEY_F7:
		choose(25)
	elif key == KEY_F6:
		choose(24)
	elif key == KEY_M:
		choose(33)
	elif key == KEY_V:
		choose(34)
	elif key == KEY_N:
		choose(35)
	elif key == KEY_R:
		choose(32)
	elif key == KEY_F3:
		leave("trial")
	elif key in [KEY_ENTER,KEY_KP_ENTER]:
		choose(20)


func choose(id: int) -> void:
	if id >= 0 and id < SUBJECTS.size():
		leave("track", id)
	elif id == 20:
		leave("trial", selected if cleared >= spans[selected].y else -1)
	elif id in [22,23,24,25,26,27,28,29,30,31]:
		leave(["story","garden","visitors","expert","sky","atlas","ink","moth","mirror","lecture"][id-22])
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
	elif id >= 10 and id < 10+spans.size() and spans[id-10].x <= cleared:
		selected = id-10
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size), Color("060817ad"))
	begin()
	plate(Rect2(121,38,1158,736))
	var current := Course.resume_chapter()
	line(Loc.t("Story") + "    %02d / %02d" % [Course.story_completed(),Course.ROOMS.size()],STORY_ROW.position+Vector2(0,23),STORY_ROW.size.x,20,GOLD,true)
	var hotkeys := ['F5','Shift+F5','F8','F9','F10','F11','F12','Shift+F12']
	for i in Course.TITLES.size():
		var title := "%s    %s" % [hotkeys[i],Loc.t(Course.TITLES[i])]
		if hotkeys[i]=='F11':
			title = Loc.t("F11   The Moth Hall")
		elif hotkeys[i]=='F12':
			title = Loc.t("F12   The Mirror Hall")
		var label := "%s   %d/%d" % [title,Course.bookmark(i),Course.pages(i)]
		var rect := Rect2(155+(i%4)*272,661+int(i/4.0)*52,264,45)
		button([22,23,26,27,28,29,30,31][i],rect,label)
		if i==current:
			draw_rect(Rect2(rect.position+Vector2(0,43),Vector2(rect.size.x,2)),MINT)
	line(Loc.t("Class journal").to_upper(),Vector2(153,88),128,22,GOLD,true)
	button(33,Rect2(289,56,181,46),'M   '+Loc.t("Library masterclass"))
	button(34,Rect2(477,56,174,46),'V   '+Loc.t("Storm masterclass"))
	button(35,Rect2(658,56,136,46),'N   '+Loc.t("Golden koi"))
	button(24,Rect2(801,56,143,46),'F6   '+Loc.t("Garden visitors"))
	button(25,Rect2(951,56,193,46),'F7   '+Loc.t("Master trials")+"   %d/%d" % [Course.checkpoint(Course.MASTER),spans[-1].y])
	button(21,Rect2(1151,56,101,46),'Esc   '+Loc.t("Back"))
	draw_line(Vector2(157,122),Vector2(1237,122),Color("6d5c42"),1.0)
	draw_line(Vector2(638,152),Vector2(638,616),SURFACE,2.0)
	line(Loc.t("Four seals"),Vector2(158,175),445,38,PAPER,true)
	line(Loc.t("Find a class"),Vector2(158,211),430,21,GOLD)
	for i in SUBJECTS.size():
		var y := 235 + i*77
		button(i,Rect2(155,y,447,65),"")
		seal(i,Vector2(197,y+32),22)
		line(str(i+1)+"     "+Loc.t(SUBJECTS[i].capitalize()),Vector2(237,y+40),175,23,TINT[i],true)
		line(Loc.t(FORMS[i].capitalize()),Vector2(438,y+40),146,21,DIM)
	if Exam.unlocked():
		button(32,RECTOR,'R     '+Loc.t("Academy Rector")+"     ·     "+Loc.t("Academy seal" if Exam.graduated() else "Duel"),true)
	else:
		paragraph(Loc.t("Follow the gold star. Talk to the students with E."),Vector2(158,554),430,62,22,DIM)
	line(Loc.t("Creature trials"),Vector2(675,175),392,34,PAPER,true)
	line("%02d    /    %02d" % [cleared,spans[-1].y],Vector2(1104,171),132,23,MINT,true)
	for i in spans.size():
		var r := Rect2(676,197+45*i,559,41)
		var unlocked := cleared >= spans[i].x
		var complete := cleared >= spans[i].y
		if unlocked:
			buttons[10+i] = r
		if selected == i or _hover == 10+i:
			draw_rect(r, SURFACE)
		if selected == i:
			draw_rect(Rect2(r.position,Vector2(4,41)),GOLD)
		var c := MINT if complete else (PAPER if unlocked else Color("929fbb"))
		line(Loc.t("Chapter %d") % (i+1),r.position+Vector2(17,28),127,20,c,true)
		line(encounters[i],r.position+Vector2(160,28),302,20,c)
		for step in range(spans[i].x,spans[i].y):
			var point := r.position+Vector2(486+(step-spans[i].x)*23,21)
			draw_circle(point,6,MINT if step < cleared else (GOLD if step == cleared else Color("404d66")))
	button(20,TRIAL,'Enter     '+Loc.t("Replay chapter" if cleared >= spans[selected].y else "Start trial"),true)
