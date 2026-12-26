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


func test_moth_journal_shortcut_resume_and_retry() -> void:
	var old := _isolate()
	var s := AcademySession.start(self,true)
	await frames(4)
	for key in [KEY_F4,KEY_F11]:
		await _key(s,key)
	if t.check(s.scene is Course and s.scene.beat==21,"the journal opens the sleeping eye"):
		t.eq(s.scene.trial.activity,"eyes","the shortcut begins at the puzzle")
		s.scene.trial._finish(true)
		await _key(s,KEY_ESCAPE)
		t.eq(Course.bookmark(5),1,"only the Moth Hall bookmark moved")
		t.eq(Course.checkpoint(),0,"an out-of-order visit skips no battles")
		t.eq(Course.resume_chapter(),0,"F5 still starts with the missing page")
		await _key(s,KEY_F11)
		if t.check(s.scene is Course and s.scene.beat==22,"the hub shortcut resumes among the moths"):
			s.scene.trial._finish(false)
			await _key(s,KEY_ESCAPE)
			t.eq(Course.bookmark(5),1,"a loss does not clear the moths")
			for i in 5:
				Save.set_value(Course.BOOK[i],Course.pages(i))
			await _key(s,KEY_F5)
			t.check(s.scene is Course and s.scene.beat==22,"F5 now resumes inside the Moth Hall")
	s.queue_free()
	await frames(3)
	_restore(old)


func test_the_letter_passes_from_the_whale_to_the_lantern() -> void:
	var old := _isolate()
	t.eq(Course.TITLES.size(),Course.BOOK.size(),"F5 in a study group has a title for each chapter")
	t.eq(View.STORY.size(),Course.ROOMS.size(),"every story beat has an opening line")
	t.eq(Course.pages(5),4,"two puzzles, two encounters")
	for invalid in [-1,5,0.5,"4",true,{},null]:
		Save.set_value(Course.BOOK[5],invalid)
		t.eq(Course.bookmark(5),0,"invalid bookmark ignored")
	for i in 4:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Course.BOOK[4],4)
	Save.set_value(Course.KEY,"ink_whale")
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"story")
	t.eq(c.beat,20,"the old vault bookmark still opens at the whale")
	c.trial._finish(true)
	for i in 4:
		c.press(KEY_ENTER)
		await frames(10)
		var d := c.trial
		t.eq(c.beat,21+i,"the stolen letter continues the story")
		t.eq(d.yard.name,&"MothHall","reading hall")
		t.eq(d.yard.ids("floor").size(),120,"the complete 24 by 20 court")
		t.eq(d.activity,["eyes","","loom",""][i],"activity in order")
		t.eq(c.destination(),["eyes","moth","loom","mother"][i],"loading page")
		t.check(Travel.PAGES.has(c.destination()) and Travel.ART[c.destination()]=="moth","matching illustrated destination")
		t.check(d.caster.draw_then_aim and d.has_meta("story_beat"),"aim mode and dialogue")
		if i in [0,2]:
			t.check(d.mystery!=null and d.active.is_empty(),"no enemy attacks during a lesson")
			t.check(d.mystery.lesson().is_empty(),"the room asks, and does not answer")
			var sight: Vector3 = d.mystery.focus()-d.yard.magister.global_position
			t.check(d.yard.magister.look_dir().dot(sight.normalized())>0.96,"the camera faces the room's question, not the ground")
			# Keep discovery first. Check the final help card separately.
			for hint in 3:
				d.mystery.ask()
				if hint < 2:
					t.check(d.mystery.lesson().is_empty() and not d.mystery.hint_line().is_empty(),
						"the first two hints give clues without revealing a spell")
			var plan: Dictionary = d.mystery.lesson()
			if i==0:
				# The moth follows the brightest light. Hitting the eye itself is a miss.
				t.check(plan.school=="light" and plan.bolt,"a Light Bolt leads the moth to the bowl")
				t.eq(plan.goal,Loc.t("Light the bowl under the eye with a Light Bolt."),"the hint names the target")
				t.eq(d.mystery.focus(),d.mystery.BOWL,"the marker points to the bowl under the eye")
				var target_bowl: Vector3 = d.mystery.focus()-d.yard.magister.global_position
				t.check(d.yard.magister.look_dir().dot(target_bowl.normalized())>0.98,"the camera faces the revealed target")
			else:
				t.check(plan.get("imbue",false) and not plan.bolt,"the loom requests a mantle")
				t.eq(View.controls(plan,false,true,false,false),Loc.t("Draw M and pause briefly. Still holding, go halfway up, curl right and pull below M. Release."),"the player learns the hook ending")
				t.eq(View.controls(plan,true,true,true,false),Loc.t("Click to fire. Try again with a smaller hook after M."),"a Snare on the wand needs a retry")
		elif i==1:
			# The story starts with three flying moths. The next ones are
			# already present in silk and must not join this first flight.
			if t.check(d.course!=null,"the campaign swarm has its writing and hatching stages"):
				t.eq(d.course.loose().size(),3,"exactly three moths start in flight")
				t.eq(d.course.silk.size(),9,"the nine reserves are still in silk")
				t.eq(d.active.size(),12,"the opening flight and all the hanging moths")
				for moth: Creature in d.active:
					t.check(moth.cid=="glyph_moth" and moth.alive,"every member of the swarm is a live glyph moth")
					t.eq(moth.memory.get("state","")=="silk",d.course.silk.has(moth),"only the reserves are wrapped")
		else:
			t.check(d.active.size()==1 and d.active[0].memory.has("mother"),"campaign lantern")
		# Encounter-specific suites solve these steps with real strokes.
		# Here we exercise the actual resolution and bookmark listeners.
		d._finish(true)
		t.eq(Course.bookmark(4),5,"finishing the new pages preserves the vault")
		t.eq(Course.bookmark(5),i+1,"chapter six progress")
		t.eq(Course.checkpoint(),[13,14,14,15][i],"only the two battles advance the trial route")
	c.queue_free()
	await frames(3)
	var replay := Course.new()
	replay.prepare(true,false,-1,"moth")
	t.eq(replay.beat,21,"review starts at the sleeping eye")
	t.eq(Course.bookmark(5),4,"review does not erase the completed bookmark")
	replay.free()
	_restore(old)


func test_master_mother_priority_and_independent_save() -> void:
	var old := _isolate()
	Save.set_value(Course.MASTER,"moth_mother")
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"expert")
	var d := c.trial
	t.check(d.challenge!=null and d.yard.name=="MothHall","Master has its own hazard clock")
	var ui := View.new()
	ui.d = d
	var a := ui._mother()
	if t.check(is_instance_valid(a),"find the lantern even with a fifth hunter"):
		var m := a.memory
		t.check(m.hard and is_instance_valid(m.get("fifth")),"expert hunt")
		t.eq(ui._guide().school,"earth","two hits on the glass")
		m.pane = 2
		t.eq(ui._guide().school,"water","exposed glass")
		m.pane = 0
		m.open_until = a.age+1.2
		t.eq(ui._guide().school,"water","a flare offers the same opening")
		d.challenge.left = 0.0
		d.challenge.tick(1.0/120.0)
		t.check(d.challenge.phase=="rest" and d.challenge.left>0,"no fresh Master lane over a dousing window")
		m.guard_until = a.age+0.5
		t.eq(ui._guide().goal,Loc.t("Keep your strokes short."),"the dousing recovery takes priority")
		m.biter = "moth_04"
		t.eq(ui._guide().goal,Loc.t("Release now. The moth will bite!"),"a live bite takes highest priority")
		m.biter = ""
	ui.free()
	d._finish(true)
	t.eq(Course.checkpoint(Course.MASTER),15,"only Master continued to the next chapter")
	t.eq(Course.checkpoint(),0,"ordinary trials remain untouched")
	t.eq(Course.bookmark(5),0,"Master does not clear the story")
	c.queue_free()
	await frames(3)
	_restore(old)
