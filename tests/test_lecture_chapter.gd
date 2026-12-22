extends "res://tests/duel_a_kit.gd"
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const View := preload("res://scripts/creatures/trial_view.gd")
const Travel := preload("res://scripts/ordan/hub/travel_screen.gd")
const SLOTS := [Course.KEY,Course.MASTER,"ordan_bestiary","settings","hub_place"]

func _isolate() -> Dictionary:
	var kept := {}
	for k in SLOTS+Course.BOOK:
		kept[k] = Save.get_value(k,{} if k in ["settings","ordan_bestiary"] else "")
	Save.set_value("settings",{"arrive":"court"})
	for k in Course.BOOK:
		Save.set_value(k,0)
	Save.set_value(Course.KEY,"")
	Save.set_value(Course.MASTER,"")
	return kept


func _restore(kept: Dictionary) -> void:
	for k in kept:
		Save.set_value(k,kept[k])
	Physique.forced = ""


func _key(s: AcademySession, code: Key, shift := false) -> void:
	for down in [true,false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.shift_pressed = shift
		k.pressed = down
		get_viewport().push_input(k)
	await frames(3)
	for i in 360:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"transition timed out")



func test_shift_f12_journal_and_resume() -> void:
	var old := _isolate()
	var s := AcademySession.start(self,true)
	await frames(4)
	await _key(s,KEY_F4)
	await _key(s,KEY_F12,true)
	if t.check(s.scene is Course and s.scene.beat==30,"journal shortcut opens the organ"):
		s.scene.trial._finish(true)
		await _key(s,KEY_ESCAPE)
		t.eq(Course.bookmark(7),1,"only the first lesson completed")
		t.eq(Course.checkpoint(),0,"independent visit unlocks no trials")
		t.eq(Course.resume_chapter(),0,"F5 still starts at the missing page")
		await _key(s,KEY_F12,true)
		if t.check(s.scene is Course and s.scene.beat==31,"hub shortcut resumes at the bell"):
			s.scene.trial._finish(false)
			await _key(s,KEY_ESCAPE)
			t.eq(Course.bookmark(7),1,"a defeat keeps the bookmark")
			await _key(s,KEY_F12)
			t.check(s.scene is Course and s.scene.beat==25,"plain F12 still opens Mirror Hall")
	s.queue_free()
	await frames(3)
	_restore(old)


func test_lecture_follows_double_and_offers_a_duel_only_on_victory() -> void:
	var old := _isolate()
	t.eq(Course.pages(7),4,"two lessons and two battles before the duel")
	t.eq(View.STORY.size(),Course.ROOMS.size(),"all chapters have opening lines")
	for invalid in [-1,5,0.5,"4",true,{},null]:
		Save.set_value(Course.BOOK[7],invalid)
		t.eq(Course.bookmark(7),0,"ignore a malformed bookmark")
	for i in 6:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Course.BOOK[6],4)
	Save.set_value(Course.KEY,"mirror_double")
	var c := Course.new()
	add_child(c)
	var visits := []
	c.rector_requested.connect(func(): visits.append("duel"))
	c.returned.connect(func(): visits.append("hub"))
	c.start(true,false,-1,"story")
	t.eq(c.beat,29,"an existing bookmark still opens on the double")
	c.trial._finish(true)
	for i in 4:
		c.press(KEY_ENTER)
		await frames(10)
		var d := c.trial
		t.eq(c.beat,30+i,"campaign continues")
		t.eq(d.yard.name,&"LectureHall","the lecture hall is part of the course")
		t.eq(d.activity,["pipes","","quill",""][i],"correct assignment")
		t.eq(c.destination(),["pipes","bell","quill","lecturer"][i],"loading page")
		t.check(Travel.PAGES.has(c.destination()) and Travel.ART[c.destination()]=="lecture","illustrated page")
		t.check(d.caster.draw_then_aim and d.has_meta("story_beat"),"aim mode and dialogue")
		var ui := View.new()
		ui.d = d
		if i in [0,2]:
			t.check(d.mystery!=null and d.active.is_empty(),"safe rehearsal")
			t.eq(ui._guide().school,"sound" if i==0 else "animation","introductory glyph")
		elif i==1:
			t.check(d.active[0].cid=="living_bell" and ui._guide().school=="telekinesis","grip the clapper")
		else:
			t.check(is_instance_valid(ui._lecturer()),"the lecturer teaches the trial")
			d._finish(false)
			c.press(KEY_ENTER)
			await frames(12)
			t.check(visits.is_empty() and c.beat==33 and Course.bookmark(7)==3,"a loss retries the lesson without awarding the duel")
			d = c.trial
		ui.free()
		d._finish(true)
		t.eq(Course.bookmark(6),5,"the double remains complete")
		t.eq(Course.bookmark(7),i+1,"chapter eight progress")
		t.eq(Course.checkpoint(),[18,19,19,20][i],"only real fights advance trial progress")
	t.check(visits.is_empty(),"do not leave before the confirmation")
	c.press(KEY_ENTER)
	c.press(KEY_ENTER)
	await frames(3)
	t.eq(visits,["duel"],"one request on victory, even on a double press")
	c.queue_free()
	await frames(3)
	var replay := Course.new()
	replay.prepare(true,false,-1,"lecture")
	t.eq(replay.beat,30,"review starts at the pipes")
	t.eq(Course.bookmark(7),4,"review does not erase the completed bookmark")
	replay.free()
	_restore(old)


func test_master_lecture_respects_the_copy_window_without_offering_the_duel() -> void:
	var old := _isolate()
	Save.set_value(Course.MASTER,"forgotten_lecturer")
	var c := Course.new()
	add_child(c)
	var visits := []
	c.rector_requested.connect(func(): visits.append("duel"))
	c.returned.connect(func(): visits.append("hub"))
	c.start(true,false,-1,"expert")
	var d := c.trial
	var ui := View.new()
	ui.d = d
	var a := ui._lecturer()
	if t.check(is_instance_valid(a) and d.challenge != null,"Master lecture"):
		var m := a.memory
		m.stage = 1
		m.sheet = 0
		d.Boss.Lecturer._lesson(a)
		var plan := ui._guide()
		t.check(plan.combo and plan.school=="water" and plan.payload=="earth","a genuine two-glyph assignment")
		var hint := View.controls(plan,false,true,false,false)
		t.check(hint.contains(Loc.t("Water")) and hint.contains(Loc.t("Earth")),"the instructions name both schools")
		d.challenge.left = 0.0
		d.challenge.tick(1.0/120.0)
		t.check(d.challenge.phase=="rest" and d.challenge.left>0,"no extra lane across the assignment")
		m.stage = 2
		d.Boss.Lecturer._lesson(a)
		m.claimed.append(m.subject)
		m.lesson = m.alternate
		t.eq(ui._guide().school,m.alternate,"show the remaining answer on Master")
	ui.free()
	d._finish(true)
	c.press(KEY_ENTER)
	await frames(3)
	t.eq(visits,["hub"],"Master ends separately")
	t.eq(Course.checkpoint(Course.MASTER),20,"Master complete")
	t.eq(Course.bookmark(7),0,"campaign unchanged")
	c.queue_free()
	await frames(3)
	_restore(old)
