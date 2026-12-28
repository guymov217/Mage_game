extends Node
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Story := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Lesson := preload("res://scripts/ordan/hub/story_glyph_panel.gd")
const Quest := preload("res://scripts/ordan/hub/quest_offer.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const View := preload("res://scripts/creatures/trial_view.gd")
var t


func _key(key: Key) -> void:
	for pressed in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.pressed = pressed
		get_viewport().push_input(ev, true)
	await get_tree().process_frame


func _draw(panel: Control) -> void:
	var trace: PackedVector2Array = panel.get("stencil")
	for i in range(trace.size()):
		var pt := Vector2(145,197) + (trace[i] - Vector2(700,100)) * 0.70
		if i == 0 or i == trace.size()-1:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.pressed = i == 0
			b.position = pt
			get_viewport().push_input(b,true)
		else:
			var motion := InputEventMouseMotion.new()
			motion.position = pt
			get_viewport().push_input(motion,true)
	await get_tree().process_frame


func test_read_or_skip_a_note_and_resume_the_same_story() -> void:
	if not t.check(Save._scratch,"isolated profile"):
		return
	Save.set_value("first_lesson_done",true)
	Save.set_value("settings",{"guidance":true})
	var s := AcademySession.start(self,true)
	for j in 12:
		await get_tree().physics_frame
	s.open_class(Path.GIVERS[0])
	t.check(s.overlay is Quest,"chapter giver")
	await _key(KEY_G)
	t.check(s.overlay is Lesson,"accepted the invitation")
	await _key(KEY_ESCAPE)
	t.check(s.overlay is Quest and Story.known().is_empty(),"skip returns to same quest with no credit")
	await _key(KEY_G)
	if s.overlay is Lesson:
		await _draw(s.overlay)
		t.check(s.overlay.passed and Story.known().has("fire"),"actual pen reaches the story notebook")
		await _key(KEY_ENTER)
	t.check(s.overlay is Quest and Path.Course.bookmark(0)==0,"drawing cannot clear the room")
	await _key(KEY_ENTER)
	for j in 600:
		if s.state=="course" and not s._busy:
			break
		await get_tree().process_frame
	if t.check(s.state=="course" and not s._busy,"start still leads to the story"):
		var course = s.scene
		var trial: CreatureDirector = course.trial
		var view := View.new()
		view.d = trial
		trial._view = view
		trial.add_child(view)
		trial.guide.go()
		await _key(KEY_G)
		t.check(s.overlay == null and not get_tree().paused,"no popups during play")
		trial._finish(true)
		for j in 100:
			await get_tree().process_frame
		t.check(trial.has_meta("margin_school") and s.overlay == null,"a win only offers the margin")
		await _key(KEY_G)
		if t.check(s.overlay is Lesson and get_tree().paused, "read the victory page"):
			var id: String = s.overlay.school
			await _draw(s.overlay)
			t.check(Story.known().has(id),"another glyph from the same story")
			await _key(KEY_ENTER)
		t.check(not get_tree().paused and s.overlay==null and course.beat==0 and Path.Course.bookmark(0)==1,"book closed, bookmark preserved")
		t.check(not trial.has_meta("margin_school"),"only one new glyph per result")
		await _key(KEY_G)
		t.check(s.overlay == null,"no chained lessons")
		await _key(KEY_ENTER)
		t.eq(course.beat,1,"advance remains available")
		for j in 5:
			await get_tree().process_frame
	get_tree().paused=false
	s.queue_free()
	await get_tree().process_frame


func test_journal_preserves_selected_chapter_when_returning_from_a_margin() -> void:
	if not t.check(Save._scratch,"isolated profile"):
		return
	Save.set_value(Path.Course.BOOK[0],Path.Course.pages(0))
	var s := AcademySession.start(self,true)
	await get_tree().process_frame
	s.open_class()
	await _key(KEY_RIGHT)
	await _key(KEY_UP)
	t.check(s.overlay is Journal and s.overlay.chapter == 0,"choose old chapter")
	await _key(KEY_J)
	t.check(s.overlay is Lesson and s.overlay.chapter == 0,"catch up without replaying a boss")
	await _key(KEY_ESCAPE)
	t.check(s.overlay is Journal and s.overlay.page == Journal.Page.STORY and s.overlay.chapter==0,"still on old chapter")
	t.eq(Path.Course.bookmark(1),0,"no story skip")
	s.queue_free()
	await get_tree().process_frame
