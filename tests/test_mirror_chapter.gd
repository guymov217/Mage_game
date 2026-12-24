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


func _key(s: AcademySession, code: Key) -> void:
	for down in [true,false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.pressed = down
		get_viewport().push_input(k)
	await frames(3)
	for i in 360:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"transition timed out")



func test_mirror_journal_resume_and_independent_bookmark() -> void:
	var old := _isolate()
	var s := AcademySession.start(self,true)
	await frames(4)
	for key in [KEY_F4,KEY_F12]:
		await _key(s,key)
	if t.check(s.scene is Course and s.scene.beat==25,"journal to the clockwork heart"):
		t.eq(s.scene.trial.activity,"pulse","journal opens the first puzzle")
		s.scene.trial._finish(true)
		await _key(s,KEY_ESCAPE)
		t.eq(Course.bookmark(6),1,"an independent save slot")
		t.eq(Course.checkpoint(),0,"no skipped trials")
		t.eq(Course.resume_chapter(),0,"F5 still starts at the missing page")
		await _key(s,KEY_F12)
		if t.check(s.scene is Course and s.scene.beat==26,"F12 resumes at the echo"):
			s.scene.trial._finish(false)
			await _key(s,KEY_ESCAPE)
			t.eq(Course.bookmark(6),1,"a loss leaves the echo unbeaten")
			for i in 6:
				Save.set_value(Course.BOOK[i],Course.pages(i))
			await _key(s,KEY_F5)
			t.check(s.scene is Course and s.scene.beat==26,"F5 now resumes in the Mirror Hall")
	s.queue_free()
	await frames(3)
	_restore(old)


func test_moth_hall_to_mirror_hall() -> void:
	var old := _isolate()
	t.eq(Course.TITLES.size(),Course.BOOK.size(),"the journal lists each chapter")
	t.eq(View.STORY.size(),Course.ROOMS.size(),"each step has an opening line")
	t.eq(Course.pages(6),5,"two puzzles, three battles")
	for invalid in [-1,6,0.5,"5",true,{},null]:
		Save.set_value(Course.BOOK[6],invalid)
		t.eq(Course.bookmark(6),0,"ignore a malformed bookmark")
	for i in 5:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Course.BOOK[5],3)
	Save.set_value(Course.KEY,"moth_mother")
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"story")
	t.eq(c.beat,24,"a previous save still opens at the lantern")
	c.trial._finish(true)
	for i in 5:
		c.press(KEY_ENTER)
		await frames(10)
		var d := c.trial
		t.eq(c.beat,25+i,"story follows the clock")
		t.eq(d.yard.name,&"MirrorHall","new hall")
		t.eq(d.activity,["pulse","","chimes","",""][i],"activity")
		t.eq(c.destination(),["pulse","echo","chimes","toad","double"][i],"travel page")
		t.check(Travel.PAGES.has(c.destination()) and Travel.ART[c.destination()]=="mirror","illustrated destination")
		t.check(d.caster.draw_then_aim and d.has_meta("story_beat"),"aim mode and dialogue")
		var ui := View.new()
		ui.d = d
		if i in [0,2]:
			t.eq(ui._guide(),{},"a puzzle gives nothing away before it is asked")
		else:
			t.eq(ui._guide().school,["","ice","","earth","fire"][i],"initial gesture prompt")
		if i in [0,2]:
			t.check(d.mystery != null and d.active.is_empty(),"no live attacker during either puzzle")
		elif i == 4:
			t.check(is_instance_valid(ui._double()),"campaign double")
		else:
			t.eq(d.active[0].cid,"wandering_echo" if i==1 else "alchemy_toad","existing real creature")
		ui.free()
		# The puzzle and boss suites exercise actual casting. Here the
		# room exits exercise the course's own resolution listeners.
		d._finish(true)
		t.eq(Course.bookmark(5),4,"the previous chapter stays cleared")
		t.eq(Course.bookmark(6),i+1,"chapter seven progress")
		t.eq(Course.checkpoint(),[15,16,16,17,18][i],"only battles advance the bestiary")
	c.queue_free()
	await frames(3)
	var replay := Course.new()
	replay.prepare(true,false,-1,"mirror")
	t.eq(replay.beat,25,"a replay starts with the heart")
	t.eq(Course.bookmark(6),5,"a replay does not erase a completed bookmark")
	replay.free()
	_restore(old)


func test_master_mirror_follows_actual_phrase_and_preserves_the_answer_window() -> void:
	var old := _isolate()
	Save.set_value(Course.MASTER,"mirror_double")
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"expert")
	var d := c.trial
	t.check(d.challenge != null and d.yard.name=="MirrorHall","Master in the same room")
	var ui := View.new()
	ui.d = d
	t.eq(ui._phrase_budget(3,0),68,"three bolts and the counter")
	t.eq(ui._phrase_budget(3,1),51,"a successful answer counts as the first bolt")
	t.eq(ui._phrase_budget(3,3),0,"do not obscure the answer window")
	t.eq(ui._phrase_budget(1,0),34,"last phase can demand a single bolt")
	var a := ui._double()
	if t.check(is_instance_valid(a),"the campaign double is present"):
		var m := a.memory
		for school: String in ["fire","earth","ice"]:
			t.eq(ui._guide().school,school,"leave Water out of the three releases")
			var ev := CastEvent.new()
			ev.spec = SpellSpec.new()
			ev.spec.subject = school
			ev.spec.form = "bolt"
			d.Boss.Prism.release(a,ev)
		t.check(ui._guide().get("release",false),"wait when the phrase is full")
		d.Boss.Prism._preview(a)
		t.eq(ui._guide().school,"water","answer the first recorded school")
		d.challenge.left = 0.0
		d.challenge.tick(1.0/120.0)
		t.check(d.challenge.phase=="rest" and d.challenge.left>0,"Master keeps the counter window clear")
		m.known.append("water")
		t.eq(ui._guide().school,"arcane","the mirror knows Water and needs its memory cleared")
		m.known.append("arcane")
		t.check(ui._guide().get("release",false),"never recommend a known Arcane Bolt")
	ui.free()
	d._finish(true)
	t.eq(Course.checkpoint(Course.MASTER),18,"Master advances alone")
	t.eq(Course.checkpoint(),0,"ordinary trial untouched")
	t.eq(Course.bookmark(6),0,"campaign untouched")
	c.queue_free()
	await frames(3)
	_restore(old)
