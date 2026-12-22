extends Node
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
const Lesson = preload("res://scripts/ordan/hub/lesson_panel.gd")
const Group = preload("res://scripts/ordan/hub/study_group.gd")
const Journal = preload("res://scripts/ordan/hub/academy_journal.gd")
var t


func _key(code: Key) -> void:
	for flag in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = flag
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _ready_for_input(s: AcademySession) -> void:
	for j in 460:
		if not s._busy:
			return
		await get_tree().process_frame
	t.check(false,"scene still changing")


func _button(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = down
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	get_viewport().push_input(event)


func _draw_in_group(g: Group) -> void:
	var pen := g.slate
	var offset := Vector2(340,220)
	var path: PackedVector2Array = Transform2D(0.,offset)*pen._path
	_button(path[0],true)
	var end := path[-1]
	var flick: bool = Lesson.FORMS[g.subject]=="bolt"
	if flick:
		for i in 18:
			path.append(end.lerp(pen._arrow+offset,(i+1)/18.))
	for i in range(1,path.size()):
		pen._origin = pen._clock() - minf(i/160.,1.)*1.49 - maxf(0.,i-160.)*0.22/18.
		var motion := InputEventMouseMotion.new()
		motion.position = path[i]
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_viewport().push_input(motion)
	_button(path[-1],false)


func test_journal_keeps_story_count_below_both_actions_and_above_hotkeys() -> void:
	for action: Rect2 in [Journal.RECTOR,Journal.TRIAL]:
		t.check(action.end.y+8.0<=Journal.STORY_ROW.position.y,"no seal or replay button over progress")
		t.check(action.position.y>197+45*7+41,"last trial remains clickable")
	t.check(Journal.STORY_ROW.end.y<661,"clear of the two chapter rows")
	var font := HubFonts.face(true)
	for text: String in ["N   Golden koi","F7   Master trials   20/20","Shift+F12    The Lecture Hall   4/4"]:
		var w := 116.0 if text.begins_with("N") else 173.0 if text.begins_with("F7") else 244.0
		var px := Lesson.fitted_size(font,text,w-2.0,22)
		t.check(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x<=w,"full label "+text)


func test_story_count_includes_puzzles_and_does_not_change_creature_trials() -> void:
	var before := Course.checkpoint()
	var saved := []
	for i in Course.BOOK.size():
		saved.append(Save.get_value(Course.BOOK[i],0))
		Save.set_value(Course.BOOK[i],Course.pages(i) if i < 5 else (2 if i == 5 else 0))
	t.eq(Course.story_completed(),23,"five chapters and two rooms")
	t.eq(Course.ROOMS.size(),34,"story denominator includes puzzles")
	t.eq(Course.checkpoint(),before,"separate trial progress")
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i],saved[i])


func test_journal_leads_to_a_real_conversation_in_the_court() -> void:
	var saved: Variant = Save.get_value("hub_place","court")
	var settings: Variant = Save.get_value("settings",{})
	Save.set_value("settings",{"arrive":"court"})
	var s := AcademySession.start(self,true)
	var hub := s.scene as AcademyHub
	t.eq(hub.study_spots.size(),16,"all reader groups have a use point")
	await _key(KEY_F4)
	t.check(s.overlay is Journal,"F4 journal")
	await _key(KEY_1)
	t.check(s.overlay==null and s.class_guide.get("target")==0,"first class marked")
	hub.walk_path([Vector2(0,0),Vector2(3.9,5.1)])
	for i in 840:
		if not hub.walking():
			break
		await get_tree().physics_frame
	for i in 10:
		var d := hub.study_spots[0].global_position - hub.magister.global_position
		hub.magister.yaw = atan2(d.x,d.z)
		hub.magister.pitch = atan2(d.y,Vector2(d.x,d.z).length())
		hub.magister.place(0.0)
		await get_tree().process_frame
	t.check(s.focus == hub.study_spots[0],"look toward fire class at %s" % hub.player_plan())
	await _key(KEY_E)
	t.check(s.overlay is Group and not get_tree().paused,"talk while world runs")
	await _key(KEY_ESCAPE)
	t.check(s.overlay==null and not hub.caster.drawing and s.state=="hub","safe return")
	s.queue_free()
	await get_tree().process_frame
	Save.set_value("settings",settings)
	Save.set_value("hub_place",saved)


func test_all_four_student_requests_draw_and_remember_real_seals() -> void:
	var old: Variant = Save.get_value(Lesson.KEY,0)
	Save.set_value(Lesson.KEY,0)
	var s := AcademySession.start(self,true)
	for i in 4:
		s.open_class(i)
		var g := s.overlay as Group
		var bolt: bool = Lesson.FORMS[i]=="bolt"
		await _key(KEY_2 if bolt else KEY_1)
		t.check(g.hint and g.step == Group.Step.QUESTION, "a wrong answer gives a hint")
		await _key(KEY_1 if bolt else KEY_2)
		t.check(g.step == Group.Step.DRAW and Lesson.saved_seals()==(1<<i)-1,"a right answer alone earns no seal")
		_draw_in_group(g)
		t.check(g.step == Group.Step.DONE and Lesson.saved_seals()==(2<<i)-1,"gesture accepted: "+Lesson.SUBJECTS[i])
		t.check(not s.scene.caster.drawing and s.scene.caster.holds.is_empty(),"lesson strokes never escape into world input")
		await _key(KEY_ENTER)
		if i<3:
			t.check(s.overlay==null and int(s.class_guide.get("target"))%4==i+1,"next missing class")
	t.check(s.overlay is Journal and s.overlay.seals==15,"journal shows full set")
	await _key(KEY_ESCAPE)
	s.open_class(4)
	t.check(s.overlay.seals==15 and not s.overlay.welcome.is_empty(),"another fire group remembers the lesson")
	await _key(KEY_ESCAPE)
	s.queue_free()
	await get_tree().process_frame
	Save.set_value(Lesson.KEY,old)


func test_review_stays_inside_the_chapter_and_preserves_look_and_save() -> void:
	var old: Variant = Save.get_value(Course.KEY,"")
	var path := Course.route()
	var groups := Course.chapters()
	t.eq(groups.size(),8,"chapter count")
	t.eq(groups[0],Vector2i(0,3),"spill, paper and both")
	t.eq(groups[-1].y,20,"last boss ends the run")
	Save.set_value(Course.KEY,path[3])
	var s := AcademySession.start(self,true)
	await _key(KEY_F4)
	var journal := s.overlay as Journal
	journal.choose(17)
	t.eq(journal.selected,1,"locked chapter skipped")
	await _key(KEY_UP)
	await _key(KEY_ENTER)
	await _ready_for_input(s)
	var course := s.scene as Course
	t.check(course.trial.caster.draw_then_aim,"aim after drawing")
	t.eq(course.trial.wizard.look,AcademySession.saved_look(),"same profile in the trial")
	for i in 3:
		t.eq(course.index,i,"review visits original chapter")
		t.check(course.trial.yard.name=="LibraryDuel" and course.trial.yard.trial_room,"chapter visits the open library")
		t.eq(course.trial.active.size(), [6,1,10][i], "chapter roster")
		t.eq(course.trial.get_meta("course_end"),3,"review ends at the third room")
		course.trial._finish(true)
		await _key(KEY_ENTER)
		for j in 9:
			await get_tree().process_frame
	await _ready_for_input(s)
	t.check(s.scene is AcademyHub and Course.checkpoint()==3,"stopped before the next chapter")
	s.queue_free()
	await get_tree().process_frame
	Save.set_value(Course.KEY,old)
	Physique.forced=""


func test_malformed_or_old_profile_does_not_unlock_classes() -> void:
	var old: Variant = Save.get_value(Lesson.KEY,0)
	for value in [["fire"], "1", true, -1, 16, 4.25, {}, null]:
		Save.set_value(Lesson.KEY, value)
		t.eq(Lesson.saved_seals(),0,"untrusted seal mask rejected")
	Save.set_value(Lesson.KEY,5.0)
	t.eq(Lesson.saved_seals(),5,"integral JSON number restored")
	t.eq(Lesson.missing(5),1,"can play lessons out of order")
	Save.set_value(Lesson.KEY,old)


func test_library_bolt_stays_charged_while_the_ward_is_up() -> void:
	var course := Course.new()
	add_child(course)
	course.start(true,true)
	var d := course.trial
	var ci := d.yard.caster
	ci.frame_clock = true
	t.check(d.yard.fountain == null and d.yard.water == null, "the ink has an open lane")
	t.check(d.yard.spawns[0].position.x < d.yard.spawns[1].position.x, "sightline faces the spill")
	var synth := StrokeSynth.new(407)
	var stroke := synth.draw({"symbol":"M","ending":"bolt","noise":0.2,"size":0.25,
			"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	var aim := d.active[2].pos()
	ci.begin(ci.wand_hand())
	ci.lock_point = aim
	for i in range(1, stroke.size()):
		while ci.drawing and ci.stroke_time() < stroke.times[i]:
			await get_tree().physics_frame
		ci.pen_to(ci.stroke.crosshair + stroke.points[i] - stroke.points[0])
	while ci.drawing and ci.stroke_time() < stroke.released_at:
		await get_tree().physics_frame
	ci.release()
	t.check(ci.charged() and d.caster.events.size() == 1 and d.caster.last_event.fired_at < 0 and d._pending.is_empty(),"flick charges before aim")
	d.guard_button = MOUSE_BUTTON_RIGHT
	d._statuses(0.0)
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	t.check(d.warded() and ci.charged(),"manual click cannot bypass the trial ward")
	d.guard_button = 0
	d._statuses(0.0)
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	t.check(not ci.charged() and d.caster.events.size() == 1 and d.caster.last_event.fired_at >= 0 and d._pending.size() == 1,"a fresh click launches after lowering ward")
	course.queue_free()
	await get_tree().process_frame
	Physique.forced=""
