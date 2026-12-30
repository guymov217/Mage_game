extends Node
## Exercise actual hub spots, the rendered trail's collision grid and
## chapter dispatch. Never require optional seals to resume the story.
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
const Exam = preload("res://scripts/ordan/hub/exam_board.gd")
const Guide = preload("res://scripts/ordan/hub/class_guide.gd")
const Group = preload("res://scripts/ordan/hub/study_group.gd")
const Journal = preload("res://scripts/ordan/hub/academy_journal.gd")
const Path = Journal.Path
const Offer = preload("res://scripts/ordan/hub/quest_offer.gd")
const Trail = preload("res://scripts/ordan/hub/campus_path.gd")
var t


func _isolate() -> Dictionary:
	var kept := {}
	for key: String in Course.BOOK + [Exam.STAMP,Course.KEY,Guide.KEY,"settings","hub_place","ordan_bestiary"]:
		kept[key] = Save.get_value(key,{} if key in ["settings","ordan_bestiary"] else "")
	Save.set_value("settings",{"arrive":"court"})
	Save.set_value(Exam.STAMP,"")
	Save.set_value(Guide.KEY,0)
	for key: String in Course.BOOK:
		Save.set_value(key,0)
	return kept


func _restore(s: AcademySession, kept: Dictionary) -> void:
	s.queue_free()
	for i in 3:
		await get_tree().process_frame
	for key in kept:
		Save.set_value(key,kept[key])
	Physique.forced = ""


func test_every_chapter_has_a_named_reachable_contact() -> void:
	var kept := _isolate()
	var s := AcademySession.start(self,true)
	var hub := s.scene as AcademyHub
	var guide := s.class_guide as Guide
	var trail := Trail.new()
	hub.add_child(trail)
	t.eq(Guide.HOSTS.size(),Course.BOOK.size(),"contact for each chapter")
	for i in Course.BOOK.size():
		s.open_class()
		var journal := s.overlay as Journal
		journal.key_press(KEY_RIGHT)
		t.eq(journal.page,Journal.Page.STORY,"track from Chapters")
		t.eq(journal.chapter,i,"first unfinished chapter in the journal")
		journal.choose(42)
		t.eq(guide.chapter,i,"first unfinished chapter")
		var station := int(Path.GIVERS[i])
		t.eq(guide.story_station,station,"track the giver listed in Chapters")
		var expected: HubSpot = hub.astronomy_spot if station == Path.LIO else hub.study_spots[station]
		t.eq(guide.destination,expected,"real interaction point")
		var name_ := "Lio" if station == Path.LIO else String(Guide.PUPILS[station]).capitalize()
		t.check(Guide.contact(guide.story_station).contains(name_),"correct pupil named")
		t.check(expected.enabled and guide.words()[1].contains(name_),"the named guide is available")
		t.eq(s.guide.step.get("station",-1),station,"the compass goes to that same person")
		t.eq(s.guide.goal_of(s.guide.step),expected.global_position,"the world route reaches their spot")
		s.focus = expected
		s.use()
		var offer := s.overlay as Offer
		if t.check(offer != null, "the marked contact offers the chapter, including Lio"):
			t.eq(offer.step.kind, "chapter", "the marked pupil offers the story")
			t.eq(offer.step.chapter, i, "tracked chapter")
			t.eq(offer.step.station, station, "matching pupil")
			t.eq(offer.step.who, name_, "matching name")
			offer.leave()
		s.focus = null
		if s.overlay != null:
			break  # An unexpected panel already failed the assertion. Do not open another over it.
		var p := guide.destination.global_position
		var goal := Vector2(p.x,-p.z)
		for room: String in ["court","hall","robing","library"]:
			var start: Vector2 = AcademyHub.ARRIVALS[room][0]
			var path := trail.route(hub,start,goal)
			if not t.check(not path.is_empty(),"path from %s to %s" % [room,name_]):
				continue
			t.check((Vector2(path[-1])*Trail.CELL).distance_to(goal)<1.5,"arrives within talk reach")
			var safe := true
			for id in path:
				var plan := Vector2(id)*Trail.CELL
				for dais: Dictionary in hub.daises.values():
					var d: Vector3 = dais.pos
					if plan.distance_to(Vector2(d.x,-d.z)) <= Tuning.f("hub.dais_r_m"):
						safe = false
			t.check(safe,"avoid stepping into the duel queue")
		Save.set_value(Course.BOOK[i],Course.pages(i))
	await _restore(s,kept)


func test_story_tracking_ignores_skipped_pages_then_reaches_rector() -> void:
	var kept := _isolate()
	Save.set_value(Course.BOOK[7],Course.pages(7))
	var s := AcademySession.start(self,true)
	var guide := s.class_guide as Guide
	t.eq(guide.story_station,Guide.HOSTS[0],"a direct late chapter is not an earlier signature")
	for i in Course.BOOK.size():
		Save.set_value(Course.BOOK[i],Course.pages(i))
	guide.follow(-1)
	t.check(guide.destination != null and guide.destination.verb=="Academy Rector","exam is next")
	Save.set_value(Exam.STAMP,"seal")
	guide.follow(-1)
	t.check(guide.destination==null,"graduation clears the story marker")
	guide.follow(0)
	t.check(guide.target==0 and guide.destination!=null,"classes still available")
	await _restore(s,kept)


func test_story_contact_and_journal_controls() -> void:
	var kept := _isolate()
	Save.set_value(Course.BOOK[0],Course.pages(0))
	Save.set_value(Course.BOOK[1],1)
	var s := AcademySession.start(self,true)
	var guide := s.class_guide as Guide
	s.open_class()
	var journal := s.overlay as Journal
	t.check(journal.page == Journal.Page.NOW and not journal.activities,"journal opens on the current objective")
	journal.key_press(KEY_TAB)
	t.check(journal.activities,"optional activities have their own page")
	journal.choose(0)
	t.eq(guide.target,0,"manual class replaces the story")
	s.open_class(guide.target)
	if t.check(s.overlay is Group,"ordinary class is independent"):
		t.eq((s.overlay as Group).subject,0,"manual class opens the chosen subject")
		(s.overlay as Group).leave()
	s.open_class()
	(s.overlay as Journal).choose(43)
	t.check(s.guide_hidden,"guide can be hidden")
	s.open_class()
	(s.overlay as Journal).choose(42)
	guide = s.class_guide as Guide
	t.check(not s.guide_hidden and is_instance_valid(guide) and guide.target==-1,"return to tracking story")
	s.focus = guide.destination
	s.use()
	var student := s.overlay as Offer
	if t.check(student != null and student.step.kind == "chapter","contact offers the campaign"):
		t.eq(student.step.station,Guide.HOSTS[1],"right student")
		t.eq(student.step.chapter,1,"chapter matches the saved page")
		student.key_press(KEY_F5)
		t.check(s.overlay == student and not student.leaving,"no competing shortcut on a chapter offer")
		student.key_press(KEY_ENTER)
		for i in 460:
			if not s._busy:
				break
			await get_tree().process_frame
		t.check(s.scene is Course and s.scene.beat==Course.STARTS[1]+1,"resume on saved page")
		t.eq(Guide.saved_seals(),0,"no class credit from the story")
	await _restore(s,kept)


func test_enter_follows_visible_journal_tab() -> void:
	for key: Key in [KEY_ENTER,KEY_KP_ENTER]:
		for activities in [false,true]:
			var selected := []
			var panel := Journal.new()
			add_child(panel)
			panel.finished.connect(func(action: String,_index: int): selected.append(action))
			panel.key_press(KEY_RIGHT)
			t.eq(panel.page,Journal.Page.STORY,"the story page follows the current objective")
			if activities:
				panel.key_press(KEY_TAB)
			panel.key_press(key)
			t.eq(selected,["trial" if activities else "story"],"Enter follows the active tab")
			panel.queue_free()
	await get_tree().process_frame


func test_guide_yields_to_prompts_and_interactions() -> void:
	var kept := _isolate()
	var s := AcademySession.start(self,true)
	var hub := s.scene as AcademyHub
	var guide := s.class_guide as Guide
	guide.follow_story()
	await get_tree().process_frame
	await get_tree().process_frame
	t.check(guide.is_visible_in_tree() and guide.size.x>0,"guide visible in the world")
	t.eq(guide.get_parent(),s.ui,"single guide belongs to the hub HUD")
	t.eq(s.ui.shown_count(),1,"no additional prompts beside the guide")
	var trail := Trail.new()
	hub.add_child(trail)
	trail.refresh(hub,guide.destination)
	t.check(trail.mesh.get_surface_count()>0,"ground markers drawn at the entrance")
	guide.trail = trail
	hub.walk_path([Vector2.ZERO,Vector2(3.9,5.1)])
	for i in 840:
		if not hub.walking():
			break
		await get_tree().physics_frame
	for i in 10:
		var d := guide.destination.global_position-hub.magister.global_position
		hub.magister.yaw = atan2(d.x,d.z)
		hub.magister.pitch = atan2(d.y,Vector2(d.x,d.z).length())
		hub.magister.place(0.0)
		await get_tree().process_frame
	if t.check(s.focus==guide.destination and s.ui.prompt!=null,"look at the marked group to talk"):
		t.check(not trail.visible,"ground trail ends at the prompt")
		var card := Rect2(guide.corner+Guide.CARD.position*guide.scale_ui,Guide.CARD.size*guide.scale_ui)
		t.check(not card.intersects(s.ui.prompt.get_global_rect()),"action prompt stays clear")
		s.use()
		await get_tree().process_frame
		await get_tree().process_frame
		t.check(s.overlay is Offer and not guide.visible and s.ui.prompt==null,"guide yields to conversation")
	await _restore(s,kept)
