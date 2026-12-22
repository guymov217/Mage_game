extends "res://tests/duel_a_kit.gd"
## Test real course transitions and displayed actions. Resolve individual
## encounters as fixtures, leaving combat and exam scoring to their suites.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")
const View := preload("res://scripts/creatures/trial_view.gd")


func _save_route() -> Dictionary:
	var old := {}
	for k: String in Course.BOOK + [Exam.STAMP,Course.KEY,Course.MASTER,"settings","hub_place","ordan_bestiary"]:
		old[k] = Save.get_value(k,{} if k in ["settings","ordan_bestiary"] else "")
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Exam.STAMP,"")
	Save.set_value("settings",{"arrive":"court"})
	Save.set_value(Course.KEY,"ink_whale")
	Save.set_value(Course.MASTER,"root_lurker")
	return old


func _restore_route(old: Dictionary) -> void:
	for key in old:
		Save.set_value(key,old[key])
	Physique.forced = ""


func _press(s: AcademySession, key: Key) -> void:
	for down: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = down
		get_viewport().push_input(ev)
	await frames(5)
	for i in 480:
		if not s._busy and (not s.scene is Course or not s.scene._changing):
			return
		await frames(1)
	t.check(false,"story transition timeout")


func _offers(d: CreatureDirector, duel: bool) -> bool:
	var ui := View.new()
	ui.d = d
	var label := ui.result_action(true,d.get_meta("course_step"),d.get_meta("course_total"))
	var expected := Loc.t("Enter the duel") if duel else ui.word("Next")
	ui.free()
	return label.ends_with(expected)


func _play_route(s: AcademySession) -> void:
	await _press(s,KEY_F5)
	var c := s.scene as Course
	if not t.check(c != null and c.beat == 20,"resume on the whale in chapter five"):
		return
	c.trial._finish(true)
	t.check(not Exam.complete() and _offers(c.trial,false),"the Mirror Hall is still unfinished")
	var resume := Course.new()
	resume.prepare(true,false,-1,"story")
	var expected := resume.beat
	resume.free()
	await _press(s,KEY_ENTER)
	if not t.check(s.scene == c and c.beat == expected and c.beat == 28 and c.destination() == "toad",
			"Enter skips the completed Moth Hall and three saved pages of the Mirror Hall just like F5"):
		return
	t.eq(Course.bookmark(6),3,"reading an existing bookmark earns no page")
	c.trial._finish(false)
	await _press(s,KEY_ENTER)
	t.check(c.beat == 28 and Course.bookmark(6) == 3,"a loss retries the toad")
	c.trial._finish(true)
	await _press(s,KEY_ENTER)
	if not t.check(c.beat == 29 and not Exam.complete(),"one remaining page before graduation"):
		return
	c.trial._finish(true)
	t.check(Exam.complete() and not Exam.graduated(),"only the Rector can award the seal")
	t.check(c.trial.get_meta("course_step") == 30 and c.trial.get_meta("course_total") == 34,
		"the story keeps the original page numbers")
	t.check(_offers(c.trial,true),"Enter describes the actual next destination")
	t.check(c.trial.has_meta("chapter_duel"),"the optional pupil duel remains available")
	t.eq(Save.get_value(Course.KEY,""),"glyph_moth","no credit for skipped creature trials")
	t.eq(Save.get_value(Course.MASTER,""),"root_lurker","no credit for Master")
	await _press(s,KEY_KP_ENTER)
	t.check(s.scene is DuelMatch and s.scene.rector and not Exam.graduated(),
		"Enter reaches the actual exam without replaying chapter eight")


func test_enter_matches_f5_across_out_of_order_story_bookmarks() -> void:
	var old := _save_route()
	Save.set_value(Course.BOOK[4],Course.pages(4)-1)
	Save.set_value(Course.BOOK[6],3)
	var s := AcademySession.start(self,true)
	await frames(6)
	await _play_route(s)
	s.queue_free()
	await frames(4)
	_restore_route(old)


func test_full_replay_and_explicit_chapter_visits_stay_linear() -> void:
	var old := _save_route()
	Save.set_value(Exam.STAMP,"seal")
	var c := Course.new()
	c.prepare(true,false,-1,"story")
	t.check(Exam.graduated() and c.beat == 0 and c._end == Course.ROOMS.size(),"full replay after graduation")
	for i in Course.ROOMS.size():
		c.beat = i
		t.eq(c._next_page(),i+1,"no skip on a full replay")
	Save.set_value(Exam.STAMP,"")
	Save.set_value(Course.BOOK[4],Course.pages(4)-1)
	c.prepare(true,false,-1,"ink")
	t.check(c.beat == 20 and c._next_page() == 21 and c._end == 34,"explicit visits still follow the story in order")
	c.prepare(true,false,-1,"story")
	t.check(c.beat == 20 and c._end == 21,"F5 recognises the last unfinished chapter")
	c.free()
	_restore_route(old)
