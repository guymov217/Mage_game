extends "res://scripts/ordan/hub/lesson_panel.gd"
## The pupils are doing the same exercise as the player. Give an answer, then
## actually draw it. The certificate is a memory of the lesson, never a buff.
signal passed(station: int)
signal retry
const Slate = preload("res://scripts/ordan/hub/lesson_slate.gd")
const PROBLEMS := [
	"Ink has spilled on my desk! How do I dry all these drops at once?",
	"The drops merged! How do I split the big one across the room?",
	"My sleeve is on fire! Can you put it out from over there?",
	"The paper box snapped shut. How do we blow it open up close?"
]
const THANKS := [
	"You saved my notes!", "That split it in two!",
	"Thanks! I still have two sleeves.", "Look! The page is free."
]
enum Step { QUESTION, DRAW, DONE }
var step := Step.QUESTION
var station := 0
var subject := 0
var hint := false
var slate: Slate
var welcome := ""


func setup(i: int) -> void:
	station = i
	subject = SUBJECTS.find(Life.school_at(i))
	if Course.bookmark(2)==Course.pages(2):
		welcome = Loc.t("The storm left a new star over the court!")
	elif Course.bookmark(1)==Course.pages(1):
		welcome = Loc.t("We planted your seed. Look at the butterflies!")
	elif Course.bookmark(0)==Course.BREAK:
		welcome = Loc.t("The ink runs all the way to the greenhouse.")
	elif Course.checkpoint() >= Course.chapters()[0].y:
		welcome = Loc.t("You cleared the library!")
	elif station==0 and Course.bookmark(0)==0:
		welcome = Loc.t("I lost a page. Will you help me find it?")
	elif seals & (1 << subject):
		welcome = Loc.t("You came back! Another round?")
	slate = Slate.new()
	slate.visible = false
	add_child(slate)
	slate.setup(SUBJECTS[subject], FORMS[subject])
	slate.learned.connect(_learned)
	queue_redraw()


func _learned(school: String, form: String) -> void:
	if leaving or step != Step.DRAW or school != SUBJECTS[subject] or form != FORMS[subject]:
		return
	step = Step.DONE
	slate.visible = false
	seals = saved_seals() | (1 << subject)
	Save.set_value(KEY,seals)
	passed.emit(station)
	Sfx.ui("tick",0.36)
	queue_redraw()


func handle_input(ev: InputEvent) -> bool:
	if ev is InputEventKey and ev.pressed and not ev.echo and (ev.physical_keycode == KEY_F4 or ev.keycode == KEY_F4):
		leave("journal")
		return true
	if not leaving and step == Step.DRAW and slate.handle_input(ev):
		return true
	return super.handle_input(ev)


func key_press(key: Key) -> void:
	match key:
		KEY_1, KEY_KP_1: choose(1)
		KEY_2, KEY_KP_2: choose(2)
		KEY_ENTER, KEY_KP_ENTER: choose(3)
		KEY_F3: choose(4)
		KEY_F5: choose(6)
		KEY_R: choose(5)


func choose(id: int) -> void:
	if id==6 and step!=Step.DRAW:
		leave("story")
		return
	if step == Step.QUESTION and id in [1,2]:
		hint = FORMS[subject] != ("bolt" if id == 1 else "burst")
		if not hint:
			step = Step.DRAW
			slate.visible = true
		Sfx.ui("tick",0.25)
	elif step == Step.DONE:
		match id:
			3:
				var next := missing(seals)
				leave("track" if next >= 0 else "journal", next)
			4: leave("trial")
			5:
				step = Step.DRAW
				retry.emit()
				slate.reset()
				slate.visible = true
	queue_redraw()


func _draw() -> void:
	begin()
	var tint: Color = TINT[subject]
	var school := Loc.t(SUBJECTS[subject].capitalize())
	var asking := step == Step.QUESTION
	plate(Rect2(18,16,460,304 if asking else 229), INK, tint)
	seal(subject, Vector2(71,71),30)
	line(String(PUPILS[station]).capitalize(),Vector2(119,66),332,32,PAPER,true)
	line(school + "    /    " + Loc.t("Classes"),Vector2(119,94),330,20,tint,true)
	draw_line(Vector2(39,112),Vector2(455,112),SURFACE,2)
	if asking:
		paragraph(Loc.t(PROBLEMS[subject]),Vector2(40,144),412,80,23,PAPER)
		if hint:
			paragraph(Loc.t("A Bolt travels far. A Burst hits nearby targets."),Vector2(40,221),414,47,18,GOLD)
		elif not welcome.is_empty():
			line(welcome,Vector2(40,230),410,19,MINT)
		button(1,Rect2(39,254,194,45),"1     "+Loc.t("Bolt"))
		button(2,Rect2(249,254,205,45),"2     "+Loc.t("Burst"))
	elif step == Step.DRAW:
		paragraph(Loc.t("Try drawing it with me."),Vector2(40,150),403,52,23,PAPER)
		line(school+"   /   "+Loc.t(FORMS[subject].capitalize()),Vector2(40,212),403,23,tint,true)
	else:
		paragraph(Loc.t(THANKS[subject]),Vector2(40,149),415,47,24,PAPER)
		for i in SUBJECTS.size():
			seal(i,Vector2(63+i*55,202),20)
		line(Loc.t("Four seals"),Vector2(272,209),180,20,MINT,true)
		if missing(seals) == -1:
			plate(Rect2(391,552,618,70),INK,GOLD)
			line(Loc.t("The four seals are yours."),Vector2(413,596),574,26,GOLD,true,true)
		button(3,Rect2(190,650,344,56),'Enter    '+Loc.t("Next class" if missing(seals) >= 0 else "Class journal"),true)
		button(4,Rect2(546,650,344,56),'F3    '+Loc.t("Start trial"))
		button(5,Rect2(902,650,310,56),'R    '+Loc.t("Try again"))
	if step!=Step.DRAW:
		var titles := ["The missing page","The dry canal","The observatory"]
		button(6,Rect2(568,733,351,41),'F5    '+Loc.t(titles[Course.resume_chapter()]))
	var footer := 'Esc    '+Loc.t("Back")
	draw_rect(Rect2(19,733,244,41),INK)
	line(footer,Vector2(32,760),216,20,DIM,true)
	draw_rect(Rect2(276,733,278,41),INK)
	line('F4    '+Loc.t("Class journal"),Vector2(290,760),250,20,GOLD,true)
