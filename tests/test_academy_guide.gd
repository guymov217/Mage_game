extends Node
## The academy leads a new player (docs/tech/academy_guidance.md): one next step from the real saves, one compass, a way
## that a wizard can walk, and nothing locked by any of it.
const Path := preload("res://scripts/ordan/hub/academy_path.gd")
const Walk := preload("res://scripts/ordan/hub/hub_walk.gd")
const Porter := preload("res://scripts/ordan/hub/academy_porter.gd")
const Journal := preload("res://scripts/ordan/hub/academy_journal.gd")
const Offer := preload("res://scripts/ordan/hub/quest_offer.gd")
const Group := preload("res://scripts/ordan/hub/study_group.gd")
const Tutor := preload("res://scripts/ordan/hub/sky_tutor.gd")
const Course := Path.Course
const Lesson := Path.Lesson
const KEYS := ["first_lesson_done", "settings", "hub_place", "guide_last", "academy_graduation_v1"]
const CELLS_OFF := 24               # cells of the measured map that may differ (rays on an edge)
var t


func _keys() -> Array:
	return KEYS + Course.BOOK + [Course.KEY, Course.MASTER, Lesson.KEY]


func _keep() -> Dictionary:
	var kept := {}
	for k: String in _keys():
		kept[k] = Save.get_value(k, null)
	return kept


func _restore(kept: Dictionary) -> void:
	for k: String in kept:
		if kept[k] == null:
			Save.set_value(k, _blank(k))
		else:
			Save.set_value(k, kept[k])


func _blank(k: String) -> Variant:
	match k:
		"first_lesson_done": return false
		"settings": return {}
		"hub_place": return "court"
	return 0 if k in Course.BOOK or k == Lesson.KEY else ""


## A save with the lesson, `story` whole chapters, the seals mask, and trial checkpoints.
func _save(lesson: bool, story := 0, seals := 0, trials: Variant = "", master: Variant = "", stamp := "") -> void:
	for k: String in _keys():
		Save.set_value(k, _blank(k))
	Save.set_value("settings", {"arrive": "court"})
	Save.set_value("first_lesson_done", lesson)
	for i in story:
		Save.set_value(Course.BOOK[i], Course.pages(i))
	Save.set_value(Lesson.KEY, seals)
	Save.set_value(Course.KEY, trials)
	Save.set_value(Course.MASTER, master)
	Save.set_value("academy_graduation_v1", stamp)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await get_tree().process_frame


func _close(s: AcademySession) -> void:
	s.queue_free()
	await get_tree().process_frame
	Physique.forced = ""


func test_the_next_step_follows_the_real_progress() -> void:
	var kept := _keep()
	# [lesson, chapters, seals, trials, master, stamp] -> the step
	for row: Array in [
			[[false], "lesson"], [[true], "chapter_0"], [[true, 1], "chapter_1"], [[true, 1, 4], "chapter_1"],
			[[true, 2, 4], "chapter_2"], [[true, 3, 12], "chapter_3"], [[true, 4, 14], "chapter_4"], [[true, 5, 15], "chapter_5"],
			[[true, 6], "chapter_6"], [[true, 7, 15], "chapter_7"],
			[[true, 8, 15], "rector"], [[true, 8, 7, "", "", "seal"], "trials"], [[true, 8, 15, "", "", "seal"], "trials"],
			[[true, 8, 15, "completed", "", "seal"], "master"], [[true, 8, 15, "completed", "completed", "seal"], ""]]:
		callv("_save", row[0])
		t.eq(String(Path.next().get("id", "")), row[1], "the next step for %s" % [row[0]])
	var ids := {}
	for s in Path.steps():
		t.check(s.kind != "class", "a class is beside the way, never on it")
		t.check(not ids.has(s.id), "step %s once in the list" % s.id)
		ids[s.id] = true
	_restore(kept)


func test_a_save_from_before_the_guide_is_never_sent_back() -> void:
	var kept := _keep()
	# A story begun without the lesson, a chapter half read before its class, and a chapter visited out of order.
	_save(false)
	Save.set_value(Course.BOOK[0], 2)
	t.eq(Path.next().id, "chapter_0", "a player with story pages is not sent to the first lesson")
	_save(true, 1)
	Save.set_value(Course.BOOK[1], 1)
	t.eq(Path.next().id, "chapter_1", "a chapter begun goes on")
	_save(false, 0, 0, Course.route()[4])
	t.eq(Path.next().id, "chapter_0", "nor is a player of the creature trials")
	_restore(kept)


func test_the_map_is_the_academy_as_built_and_every_goal_has_a_way() -> void:
	var kept := _keep()
	_save(true)
	var s := AcademySession.start(self, true)
	await _frames(6)
	var hub := s.scene as AcademyHub
	var live: Dictionary = Walk.measure(hub)
	var file: RefCounted = Walk.open()
	t.eq(live.rows.size(), file.size.y, "the map's height")
	var off := 0
	for y in mini(live.rows.size(), file.size.y):
		for x in file.size.x:
			if live.rows[y][x] != file.rows[y][x]:
				off += 1
	t.check(off <= CELLS_OFF, "data/hub_walk.json is the academy as built (%d cells differ; run the hub_walk_bake probe)" % off)
	var guide := s.guide
	var from := {}
	for id: String in AcademyHub.ARRIVALS:
		from[id] = AcademyHub.ARRIVALS[id][0]
	var steps := Path.steps()
	for i in Path.TEACHERS * 4:
		steps.append(Path.class_step(i % Path.TEACHERS, i))
	for id: String in from:
		for step in steps:
			if step.kind == "rector":
				continue    # its desk is there only once the lectures are read (below)
			var goal: Vector3 = guide.goal_of(step)
			t.check(goal.is_finite(), "%s is somewhere in the academy" % step.id)
			var way: PackedVector2Array = guide.walk.route(from[id], Vector2(goal.x, -goal.z))
			var last := way[-1] if not way.is_empty() else Vector2.INF
			t.check(last.distance_to(Vector2(goal.x, -goal.z)) < Tuning.f("hub.use_reach_m"), "a way from %s to %s %d ends at it" % [id, step.id, step.station])
	await _close(s)
	_save(true, 8, 15)
	s = AcademySession.start(self, true)
	await _frames(60)
	t.eq(String(s.guide.step.id), "rector", "the story read, the compass is for the Rector")
	t.check(s.guide.goal_of(s.guide.step).is_finite() and s.guide.way.size() > 2, "at the desk in the great hall, up the steps")
	await _close(s)
	_restore(kept)


## A wizard who only walks where the compass points gets there, whatever is in between.
func test_walking_where_the_compass_points_reaches_the_lab_the_library_and_the_great_hall() -> void:
	var kept := _keep()
	for row: Array in [[[false], "lesson"], [[true, 3, 14], "chapter_3"], [[true, 7, 15], "chapter_7"], [[true, 8, 15], "rector"]]:
		callv("_save", row[0])
		var s := AcademySession.start(self, true)
		await _frames(60)
		var hub := s.scene as AcademyHub
		var guide := s.guide
		t.eq(String(guide.step.id), row[1], "the compass is for %s" % row[1])
		guide.lead()
		await _frames(120)
		t.check(guide.way.size() > 2 and not guide.arrived, "%s is out of sight: the compass shows a corner on the way" % row[1])
		var first: Vector3 = guide.toward
		var gap := INF
		for i in 120 * 40:
			var to := Vector2(guide.toward.x, -guide.toward.z) - hub.player_plan()
			gap = to.length()
			if guide.arrived and gap < 2.6:
				break
			hub.magister.yaw = atan2(to.x, -to.y)
			hub.caster.keys.w = true
			await get_tree().physics_frame
		hub.caster.keys.w = false
		t.check(guide.arrived and gap < 2.6, "walking by the compass reaches %s (at %s)" % [row[1], hub.player_plan()])
		await _frames(60)
		t.check(guide.toward.distance_to(first) > 1.5, "it moved on ahead of him")
		await _close(s)
	_restore(kept)


func test_only_who_matters_and_the_four_teachers_offer_a_prompt() -> void:
	var kept := _keep()
	_save(true, 3, 14)      # Teo asks for the living atlas, in the library
	var s := AcademySession.start(self, true)
	await _frames(60)
	var hub := s.scene as AcademyHub
	var open: Array = range(hub.study_spots.size()).filter(func(i: int) -> bool: return hub.study_spots[i].enabled)
	t.eq(open, [0, 1, 2, 3, 14], "four teachers and Teo")
	var words := {}
	for i: int in open:
		words[hub.study_spots[i].who + hub.study_spots[i].verb] = true
	t.eq(words.size(), open.size(), "no two of them say the same")
	t.eq(hub.study_spots[14].verb, "The living atlas", "the one who asks offers the chapter")
	t.check(s.class_guide != null and s.ui.shown_count() == 1, "one compass: which way, what is next, who, where")
	# Off: the academy as it was, without a compass, and every table open again.
	s.set_guidance(false)
	await _frames(60)
	t.check(s.guide.step.is_empty() and s.guide.way.is_empty(), "guidance off: nothing to point at")
	t.eq(s.ui.shown_count(), 0, "and a calm screen shows nothing")
	t.eq(hub.study_spots.filter(func(p: HubSpot) -> bool: return p.enabled).size(), 16, "all sixteen tables talk")
	t.check(not s.guide.porter.spot.enabled, "the porter is off duty")
	# A class picked in the journal is still shown, because the player asked for it.
	await _key(KEY_F4)
	await _key(KEY_2)
	t.check(s.class_guide != null and int(s.class_guide.target) % 4 == 1 and s.guide.way.size() >= 2, "a class picked by hand gets the compass")
	await _close(s)
	_restore(kept)


func test_the_giver_offers_the_story_and_the_journal_keeps_the_classes() -> void:
	var kept := _keep()
	_save(true)
	var s := AcademySession.start(self, true)
	await _frames(60)
	s.open_class(0)
	t.check(s.overlay is Offer, "Nera asks first")
	await _frames(2)
	t.eq((s.overlay as Offer).buttons.size(), 2, "go, or walk on")
	for k: Key in [KEY_1, KEY_2, KEY_3]:
		await _key(k)
		t.check(s.overlay is Offer, "no third answer")
	await _key(KEY_ESCAPE)
	s.open_class()
	await _key(KEY_1)
	t.check(s.overlay == null and s.guide.step.get("picked",false), "journal can still point to Fire")
	s.open_class(s.class_guide.target)
	t.check(s.overlay is Group and s.overlay.subject == 0,"the tracked class has priority")
	s.class_guide.target = -1
	await _key(KEY_ESCAPE)
	for i in s.scene.study_spots.size():
		t.eq(s.scene.study_spots[i].enabled, i == 0, "a newcomer finds one person to talk to (table %d)" % i)
	s.open_class(1)
	t.check(s.overlay is Group, "Tavi, who has no errand, opens the class at once")
	await _key(KEY_ESCAPE)
	s.open_class(0)
	await _key(KEY_ESCAPE)
	t.check(s.overlay == null and s.state == "hub", "Esc walks on")
	s.open_class(0)
	await _key(KEY_ENTER)
	for i in 600:
		if not s._busy:
			break
		await get_tree().process_frame
	t.check(s.state == "course" and (s.scene as Course).mode == "story" and (s.scene as Course).beat == 0, "Enter opens the first page of the chapter")
	t.check(not is_instance_valid(s.guide) and s.class_guide == null, "no guide inside a chapter")
	await _close(s)
	_save(true, 2, 12)
	s = AcademySession.start(self, true)
	await _frames(60)
	s.open_class(Path.LIO)
	t.check(s.overlay is Offer, "Lio asks about the storm")
	await _key(KEY_1)
	t.check(s.overlay is Offer, "Lio offers just the storm")
	for i in 4:
		t.check(s.scene.study_spots[i].enabled, "the first chapter read, the teachers offer their classes")
	await _key(KEY_ESCAPE)
	s.open_class()
	await _key(KEY_LEFT)
	await _key(KEY_S)
	t.check(s.overlay is Tutor, "the journal still has Lio’s two questions")
	await _close(s)
	_restore(kept)


## The way to the next page of the story is always shown. Only the porter's voice is for a new player, or for one who asks.
func test_the_story_is_always_led_and_the_porter_stops_talking() -> void:
	var kept := _keep()
	_save(false)
	var s := AcademySession.start(self, true)
	await _frames(60)
	t.check(s.guide.led and s.guide.said_by == Porter.NAME and s.ui.shown_count() == 1, "a new player: the porter speaks, the line is up")
	await _close(s)
	_save(true)
	s = AcademySession.start(self, true)
	await _frames(60)
	t.check(s.guide.led, "still led to the first chapter")
	# The first chapter is read: its tick, once, and the hand lets go.
	Save.set_value(Course.BOOK[0], Course.pages(0))
	s.guide.hush()
	await _frames(90)
	t.check(s.guide.led and not s.guide.voiced and s.guide.porter.mood == Porter.WAITING, "the first chapter read, the porter stands easy")
	t.eq(s.guide.said, "", "and says nothing")
	t.eq(s.class_guide.done_title, "The missing page", "the chapter is ticked off")
	await _close(s)
	# Every step of the story after it: the compass and its words, and no voice. The trials are the player's own business.
	for row: Array in [[[true, 1], "chapter_1"], [[true, 3, 14], "chapter_3"], [[true, 6, 15], "chapter_6"],
			[[true, 7, 15], "chapter_7"], [[true, 8, 15], "rector"], [[true, 8, 15, "", "", "seal"], "trials"]]:
		callv("_save", row[0])
		s = AcademySession.start(self, true)
		await _frames(90)
		var guide := s.guide
		var hub := s.scene as AcademyHub
		t.eq(String(guide.step.id), row[1], "the mark is for %s" % row[1])
		if row[1] != "trials":
			t.check(guide.led and guide.way.size() >= 2 and s.ui.shown_count() == 1, "%s: the way and one line" % row[1])
			t.check(guide.porter.mood == Porter.WAITING and guide.said_by != Porter.NAME, "%s: the porter says nothing" % row[1])
			await _close(s)
			continue
		t.check(not guide.led and guide.said == "" and s.ui.shown_count() == 0, "%s: no task, no compass and no voice" % row[1])
		await _close(s)
	# Asking is one key in the journal, and only for this step.
	_save(true, 3, 14)
	s = AcademySession.start(self, true)
	await _frames(60)
	await _key(KEY_F4)
	await _key(KEY_ENTER)
	await _frames(20)
	t.check(s.overlay == null and s.guide.led and s.guide.said.contains("Teo"), "Follow the compass: he is led to Teo, and the porter says so")
	t.eq(s.ui.shown_count(), 1, "with the line")
	Save.set_value(Course.BOOK[3], Course.pages(3))
	await _frames(90)
	t.check(s.guide.led and not s.guide.voiced, "the step done, the porter is quiet again")
	await _close(s)
	_restore(kept)


## A class ends where it began, and the compass still points where the story is.
func test_a_class_beside_the_way_leaves_the_compass_alone() -> void:
	var kept := _keep()
	_save(true, 1)
	var s := AcademySession.start(self, true)
	await _frames(60)
	s.open_class(2)
	t.check(s.overlay is Offer, "Liri asks for the dry canal")
	await _key(KEY_ESCAPE)
	s.open_class(2, null, true)
	var g := s.overlay as Group
	g.step = Group.Step.DRAW
	g._learned("water", "bolt")
	await _key(KEY_ENTER)
	await _frames(60)
	t.check(s.overlay == null and int(s.class_guide.target) == -1, "the page closes")
	t.eq(String(s.guide.step.id), "chapter_1", "and the compass is for the dry canal")
	t.check(s.guide.led and not s.guide.voiced and s.ui.shown_count() == 1, "with the line, without a voice")
	await _close(s)
	_restore(kept)


func test_the_porter_greets_once_for_each_step() -> void:
	var kept := _keep()
	_save(false)
	var s := AcademySession.start(self, true)
	await _frames(30)
	t.eq(s.guide.said_by, Porter.NAME, "the porter speaks first")
	t.eq(s.guide.said, Loc.t("Welcome! Your first lesson is in the Lab Tower."), "and says where to go")
	s.guide.hush()
	await _frames(90)
	t.eq(s.guide.said, "", "he does not say it again")
	Save.set_value("first_lesson_done", true)
	await _frames(90)
	t.check(s.guide.said.contains("Nera"), "a new step, a new name: %s" % s.guide.said)
	s.guide.porter.spot.action.call()
	t.check(s.overlay is Journal, "asking him the way opens the journal")
	await _close(s)
	var was := Loc.code()
	for lang: Array in Loc.LANGS:
		Loc.apply(String(lang[0]))
		t.check(Porter.line_for(Path.class_step(0)).contains("Nera"), "%s: the line names who waits" % lang[0])
	Loc.apply(was)
	_restore(kept)


## Each page of the journal: every button on the plate, none over another, and the old numbers still reachable.
func test_the_journal_opens_on_what_is_next_and_keeps_the_rest_a_step_away() -> void:
	var kept := _keep()
	for row: Array in [[false], [true, 1, 1, Course.route()[3]], [true, 8, 15, "completed", "", "seal"], [true, 8, 15, "completed", "completed", "seal"]]:
		callv("_save", row)
		var s := AcademySession.start(self, true)
		await _frames(6)
		await _key(KEY_F4)
		var j := s.overlay as Journal
		t.eq(j.page, Journal.Page.NOW, "it opens on what is next")
		var reach := {}
		for i in Journal.PAGES.size():
			j.queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			var ids := j.buttons.keys()
			t.check(ids.size() > 4, "page %d is drawn (%d buttons)" % [i, ids.size()])
			t.check(i > 0 or ids.size() <= 9, "the first page is not a wall of buttons: four tabs, Back, two for the step, the guidance and the map (%d)" % ids.size())
			for a: int in ids.size():
				reach[ids[a]] = true
				var r: Rect2 = j.buttons[ids[a]]
				t.check(Journal.PLATE.encloses(r), "page %d button %d on the plate" % [i, ids[a]])
				for b: int in range(a + 1, ids.size()):
					t.check(not r.grow(-1.0).intersects(j.buttons[ids[b]]), "page %d: %d over %d" % [i, ids[a], ids[b]])
			await _key(KEY_RIGHT)
		t.eq(j.page, Journal.Page.NOW, "the pages turn round")
		var now := Course.resume_chapter()
		t.eq(j.chapter_id(now), 22, "the current chapter resumes the story")
		t.eq(j.chapter_id(0), 22 if now == 0 else -1, "a read first page does not pretend to open")
		for id: int in [0, 1, 2, 3, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 33, 34, 35]:
			t.check(reach.has(id) or id == Journal.CHAPTER_IDS[now], "button %d is still in the journal" % id)
		await _key(KEY_G)
		t.check(not Path.enabled(), "G turns the guidance off")
		await _key(KEY_ESCAPE)
		t.check(s.class_guide == null, "and the line is gone")
		await _close(s)
	_restore(kept)


## The compass on the screen: straight ahead is its middle, right is right, and behind him it waits at the end to turn to.
func test_the_compass_shows_which_way_to_turn() -> void:
	var kept := _keep()
	_save(true, 1)
	var s := AcademySession.start(self, true)
	await _frames(60)
	var hub := s.scene as AcademyHub
	var to: Vector3 = s.guide.toward - hub.player_pos()
	for off: float in [0.0, 40.0, -40.0, 150.0, -150.0]:
		hub.magister.yaw = atan2(to.x, to.z) + deg_to_rad(off)      # a turn to the left leaves the goal on the right
		await _frames(12)
		t.check(absf(s.class_guide.bearing(s.guide) - off) < 4.0, "turned %d degrees away: %.1f" % [off, s.class_guide.bearing(s.guide)])
	t.check(s.guide.left() > 3.0 and s.guide.left() <= s.guide.reach, "how far is what is left of the way")
	t.eq(s.guide.find_children("*", "GeometryInstance3D", false, false).size(), 0, "nothing hangs or lies in the world")
	await _close(s)
	_restore(kept)


func test_the_settings_turn_it_off_and_on() -> void:
	var kept := _keep()
	_save(true)
	var s := AcademySession.start(self, true)
	await _frames(6)
	s.open_pause("settings")
	t.check(s.ui.items.has(["guidance", "Guidance on"]), "the settings say it is on")
	s._on_pause("guidance")
	t.check(s.ui.items.has(["guidance", "Guidance off"]) and not Path.enabled(), "one press turns it off")
	s._on_pause("guidance")
	t.check(Path.enabled() and s.class_guide != null, "and on again")
	s.close_pause()
	await _close(s)
	_restore(kept)


## Everything that can be used says what kind of thing it is, over it and beside its prompt (Guy, 25 December).
func test_every_usable_thing_is_signed() -> void:
	var kept := _keep()
	_save(true, 1)
	var s := AcademySession.start(self, true)
	await _frames(60)
	const Signs := preload("res://scripts/ordan/hub/hub_signs.gd")
	var hub := s.scene as AcademyHub
	var stories := 0
	for spot: HubSpot in hub.spots:
		if spot.kind != "use" or spot == s.guide.porter.spot or not spot.enabled:
			continue
		t.check(Signs.SORTS.has(spot.sort), "%s says what it is" % spot.name)
		t.check(Signs.note(s.signs.sort_of(spot)) != "" and Signs.name_of(spot) != "", "%s has its words" % spot.name)
		stories += int(s.signs.sort_of(spot) == "story")
	t.eq(stories, 1, "one thing belongs to the story")
	t.check(s.signs.is_goal(hub.study_spots[2]), "Liri, who asks for the dry canal")
	t.check(s.signs.is_marked(hub.study_spots[2]) and not s.signs.is_marked(hub.study_spots[0]), "the gold mark is over her and nobody else")
	t.check(s.signs.shown.size() <= Signs.MOST, "a handful of signs")
	await _close(s)
	_restore(kept)
