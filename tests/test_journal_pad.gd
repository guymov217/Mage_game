extends Node
## A single chapter offer leaves Lio and every lesson reachable by controller.
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Tutor := preload("res://scripts/ordan/hub/sky_tutor.gd")
const Sheet := preload("res://scripts/ordan/hub/academy_map.gd")
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Course := Path.Course
var t


func _button(key: JoyButton, pressed := true) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = key
	ev.pressed = pressed
	return ev


func _pad(key: JoyButton) -> void:
	get_viewport().push_input(_button(key))
	get_viewport().push_input(_button(key,false))
	await get_tree().process_frame


func test_every_class_reachable_without_a_hub_ui_parent() -> void:
	var expected := [["storm_tutor",-1],["track",0],["track",1],["track",2],["track",3],["seminar",-1],["wind",-1],["koi",-1]]
	for i in expected.size():
		var j := Journal.new()
		add_child(j)
		var exits := []
		j.finished.connect(func(action: String, target: int): exits.append([action,target]))
		j.handle_input(_button(JOY_BUTTON_LEFT_SHOULDER))
		t.eq(j.page,Journal.Page.CLASSES,"one tab to the left")
		t.check(j._pad,"direct pad event updates hints without HubUI")
		j.handle_input(_button(JOY_BUTTON_DPAD_UP))
		t.eq(j.class_index,expected.size()-1,"up wraps to the last class")
		for n in i+1:
			j.handle_input(_button(JOY_BUTTON_DPAD_DOWN))
		j.handle_input(_button(JOY_BUTTON_RIGHT_SHOULDER))
		t.eq(j.page,Journal.Page.NOW,"shoulder still turns the page")
		j.handle_input(_button(JOY_BUTTON_DPAD_LEFT))
		j.handle_input(_button(JOY_BUTTON_A,false))
		t.check(exits.is_empty(),"release and tab changes never start a lesson")
		j.handle_input(_button(JOY_BUTTON_A))
		j.handle_input(_button(JOY_BUTTON_A))
		t.eq(exits,[expected[i]],"one action for class row %d" % i)
		j.free()


func test_pad_reaches_lio_and_tracking_without_adding_a_quest_action() -> void:
	if not t.check(Save._scratch and not Save.boxed,"isolated test profile required"):
		return
	Save._flush()
	var prior := Save.data
	var forced := Physique.forced
	Save.data = Save.DEFAULTS.duplicate(true)
	Save.set_value("settings",{"arrive":"court"})
	Save.set_value("first_lesson_done",true)
	for i in 2:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Path.Lesson.KEY,12)
	var s := AcademySession.start(self,true)
	for i in 60:
		await get_tree().physics_frame
	s.open_class(Path.LIO)
	await _pad(JOY_BUTTON_Y)
	t.check(s.overlay is Offer,"the chapter offer owns input")
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_Y)
	t.check(s.overlay is Journal and s.overlay._pad,"Y opens a controller journal")
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_A)
	t.check(s.overlay is Tutor,"Lio can still teach the storm lesson")
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_Y)
	await _pad(JOY_BUTTON_DPAD_LEFT)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	t.check(s.overlay == null and s.guide.step.get("picked",false) and s.guide.step.get("subject",-1) == 0,"the first table leads to Fire")
	t.eq(Course.resume_chapter(),2,"no story skip")
	t.eq(Journal.saved_seals(),12,"no free seal")
	await _pad(JOY_BUTTON_BACK)
	t.check(s.overlay is Sheet,"View still opens the academy map")
	s.queue_free()
	await get_tree().process_frame
	Physique.forced = forced
	Save._flush()
	Save.data = prior
	Save.save()
