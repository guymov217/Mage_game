extends "res://scripts/ordan/hub/lesson_panel.gd"
## The pupils are doing the same exercise as the player. Give an answer, then
## actually draw it. The certificate is a memory of the lesson, never a buff.
signal passed(station: int)
signal retry
const Slate = preload("res://scripts/ordan/hub/lesson_slate.gd")
const LEFT_ANSWER := Rect2(356,660,330,50)
const RIGHT_ANSWER := Rect2(714,660,330,50)
const DRAW_BACK := Rect2(321,37,139,44)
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
var selected := 1    # screen order, independent of the answer
var slate: Slate
var welcome := ""
var on_way := false                # this class is the step the gold star is for: after it, the star moves on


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
	selected = 3
	buttons.clear()
	_hover = -1
	slate.visible = false
	seals = saved_seals() | (1 << subject)
	Save.set_value(KEY,seals)
	passed.emit(station)
	Sfx.ui("tick",0.36)
	queue_redraw()


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	if ev is InputEventJoypadButton or ev is InputEventKey or ev is InputEventMouseButton:
		queue_redraw()
	# Back is a link, never the beginning of a stroke. A stroke already
	# underway may cross or end on it without leaving the lesson.
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and hit(ev.position) == 0:
		leave()
		return true
	if step == Step.DRAW and slate.handle_input(ev):
		return true
	if ev is InputEventMouseMotion and step != Step.DRAW:
		var focus := hit(ev.position)
		if focus > 0:
			selected = focus
	if ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_DPAD_LEFT: _select(false)
			JOY_BUTTON_DPAD_RIGHT: _select(true)
			JOY_BUTTON_A: _confirm()
			_: return super.handle_input(ev)
		return true
	return super.handle_input(ev)


func _select(right: bool) -> void:
	if step == Step.DRAW:
		return
	_hover = -1
	if step == Step.QUESTION:
		selected = 2 if right else 1
	else:
		selected = 5 if right else 3
	queue_redraw()


func _confirm() -> void:
	if step != Step.DRAW:
		choose(selected)


func key_press(key: Key) -> void:
	match key:
		KEY_LEFT: _select(false)
		KEY_RIGHT: _select(true)
		KEY_ENTER, KEY_KP_ENTER: _confirm()
		# Previous recordings can still answer the same question.
		KEY_1, KEY_KP_1: choose(1)
		KEY_2, KEY_KP_2: choose(2)
		KEY_R: choose(5)


func choose(id: int) -> void:
	if leaving:
		return
	if id == 0:
		leave()
		return
	if step == Step.QUESTION and id in [1,2]:
		selected = id
		hint = FORMS[subject] != ("bolt" if id == 1 else "burst")
		if not hint:
			step = Step.DRAW
			buttons.clear()
			_hover = -1
			slate.visible = true
		Sfx.ui("tick",0.25)
	elif step == Step.DONE:
		match id:
			3:
				if on_way:
					leave()
					return
				var next := missing(seals)
				leave("track" if next >= 0 else "journal", next)
			5:
				step = Step.DRAW
				buttons.clear()
				_hover = -1
				retry.emit()
				slate.reset()
				slate.visible = true
	queue_redraw()


func _back(r: Rect2, pad: bool) -> void:
	buttons[0] = r
	var label := ("B   " if pad else "Esc   ") + Loc.t("Back")
	line(label,r.position+Vector2(8,28),r.size.x-16,21,MINT if _hover==0 else DIM,true,true)


func _draw() -> void:
	begin()
	var pad := get_parent() is HubUI and (get_parent() as HubUI).pad
	var confirm := confirm_key()+"   "
	var tint: Color = TINT[subject]
	var pupil := String(PUPILS[station]).capitalize()
	var school := Loc.t(SUBJECTS[subject].capitalize())
	if step == Step.DRAW:
		# The slate on the other side already shows the form and how to finish.
		plate(Rect2(18,16,460,154), INK, tint)
		seal(subject,Vector2(71,71),30)
		line(pupil,Vector2(119,66),197,31,PAPER,true)
		line(school,Vector2(119,95),318,21,tint,true)
		_back(DRAW_BACK,pad)
		paragraph(Loc.t("Try drawing it with me."),Vector2(40,133),414,45,22,PAPER)
		return
	plate(Rect2(330,417,740,313),INK,tint)
	seal(subject,Vector2(391,474),30)
	line(pupil,Vector2(441,470),245,32,PAPER,true)
	line(school + "    /    " + Loc.t("Classes"),Vector2(441,498),412,20,tint,true)
	_back(Rect2(893,449,151,44),pad)
	draw_line(Vector2(356,523),Vector2(1044,523),SURFACE,2)
	if step == Step.QUESTION:
		paragraph(Loc.t(PROBLEMS[subject]),Vector2(358,559),686,63,26,PAPER)
		if hint or seals == 0:
			var clue := Loc.t("A Bolt travels far. A Burst hits nearby targets.")
			if hint:
				clue = Loc.t("Try again") + "    ·    " + clue
			paragraph(clue,Vector2(358,624),686,45,21,GOLD if hint else DIM)
		elif not welcome.is_empty():
			line(welcome,Vector2(358,628),685,21,MINT)
		button(1,LEFT_ANSWER,(confirm if selected==1 else "")+Loc.t("Bolt"),selected==1)
		button(2,RIGHT_ANSWER,(confirm if selected==2 else "")+Loc.t("Burst"),selected==2)
		var h := Vector2(700,685)
		for side in [-1.0,1.0]:
			var tip := Vector2(side*9.0,0.0)
			draw_polyline(PackedVector2Array([h+Vector2(side*3.0,-6),h+tip,h+Vector2(side*3.0,6)]),DIM,1.8,true)
	else:
		paragraph(Loc.t(THANKS[subject]),Vector2(358,559),686,55,26,PAPER)
		for i in SUBJECTS.size():
			seal(i,Vector2(379+i*54,615),19)
		var done := missing(seals)==-1
		line(Loc.t("The four seals are yours.") if done else Loc.t("Four seals"),Vector2(586,623),456,21,MINT,true)
		var onward := "Next" if on_way else ("Class journal" if done else "Next class")
		button(3,Rect2(356,660,404,50),(confirm if selected==3 else "")+Loc.t(onward),selected==3)
		button(5,Rect2(775,660,269,50),(confirm if selected==5 else "")+Loc.t("Try again"),selected==5)
