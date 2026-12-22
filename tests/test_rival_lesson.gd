extends Node
const Kit := preload("res://tests/duel_c_kit.gd")
const Study := preload("res://scripts/ordan/book/cast_record.gd")
const Ink := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Tutor := preload("res://scripts/duel/rival_lesson.gd")
var t


func _offer(school: String) -> Dictionary:
	return {"mode":"bot","foe":"bot","bot_tier":2,"arena":"courtyard","rival_lesson":school,
		"round_s":45.0,"final_test_at_s":35.0,"max_rounds":5,"rounds_to_win":3,"full_replay":true}


func test_regular_duels_reject_conflicting_or_unknown_lessons() -> void:
	for key in ["coop","party","school_lab","cup","training","teams","ranked","open_arena","rector",
			"demo","dedicated","ghost","replica","playback","scroll_trial","bans"]:
		var o := _offer("metal")
		o[key] = true
		t.check(not Tutor.requested(o), "incompatible " + key)
	for school in ["", "unknown", "fire", "illusion"]:
		t.check(not Tutor.requested(_offer(school)), "no override " + school)
	var remote := _offer("lightning")
	remote.mode = "net"
	var m := Kit.start(self, remote)
	t.check(not m.opts.has("rival_lesson") and not m.court.has_node("RivalLesson"), "no remote training")
	await Kit.close(self, m)


func _join(school: String) -> DuelMatch:
	var m := Kit.start(self, _offer(school))
	Study.attach(m.court, m.casters)
	var pupil: CasterInput = m.inputs[0]
	pupil.frame_clock = true
	pupil.cam.frame_clock = true
	pupil.human = false
	t.check(m.opts.rounds_to_win == 1 and m.opts.max_rounds == 1 and not m.opts.full_replay, "one spar")
	t.check(m.archive == null and not m.opts.party and not m.opts.school_lab, "no review or social rules")
	t.check(await Kit.fight(self, m), "both bowed")
	return m


func _wait_for_example(m: DuelMatch, school: String) -> bool:
	var tutor := m.court.get_node("RivalLesson") as Tutor
	var ink := (m.court.get_node("CastRecord") as Study).study
	for step in 640:
		if tutor.released > 0:
			break
		await Kit.steps(self, 1)
	var ev: CastEvent = m.casters[1].last_event
	var info := "no event" if ev==null else "%s %s %s" % [ev.spec.subject, ev.spec.form, ev.spec.quality]
	print("  mentor ", school, " at ", m.clock, " read ", info, " seen ", ink.pages.get(0,{}))
	return t.check(tutor.released==1 and tutor.examples==1 and ev.spec.form=="bolt" and ev.mana_before > ev.mana_after and
		ink.pages.get(0,{}).has(school), "visible paid opening " + school + " " + info)


func _answer(m: DuelMatch, school: String) -> void:
	await Kit.steps(self, 40)
	var ci: CasterInput = m.inputs[0]
	var sym: String = Grammar.school(school).symbol
	var recipe := {"symbols":[sym], "ending":"bolt", "size":0.23, "speed":1.2, "noise":0.0,
		"feint":false, "comma_s":0.55, "echo":false}
	var hand := BotHand.new(12)
	if not t.check(hand.start(ci, recipe, get_viewport().get_visible_rect().size, 0.0), "pen down"):
		return
	for i in 600:
		await Kit.steps(self, 1)
		if hand.advance(ci) != "":
			break
	var cs: Caster = m.casters[0]
	if t.check(ci.charged() and cs.last_event.spec.subject==school, "recognise the pupil with the normal alternatives " + school):
		t.check(not Ink.copied(school), "no reward before release")
		t.check(cs.fire({"point":m.wizard(1).tip()+Vector3.UP*5.0}), "ordinary aim and fire")
		await Kit.steps(self, 10)
		t.check(Ink.copied(school) and m.court.get_node("RivalLesson").answered, "the student earns " + school)


func test_each_tower_has_a_visible_paid_opening_and_a_real_answer() -> void:
	for school in Tutor.Tower.RIVALS.values():
		var m := await _join(school)
		if await _wait_for_example(m, school):
			await _answer(m, school)
		await Kit.close(self, m)


func test_the_teacher_repeats_then_fights_under_the_normal_rules() -> void:
	var m := await _join("lightning")
	var teacher := m.court.get_node("RivalLesson") as Tutor
	for step in 2100:
		if teacher.finished:
			break
		await Kit.steps(self,1)
	t.check(teacher.finished and teacher.attempts==2 and teacher.released==2, "two demonstrations")
	t.check(m.bot.brain == teacher.original and m.bot.caster.symbols == teacher.original_symbols, "normal tactics restored")
	t.check(not Ink.copied("lightning"), "watching both without responding earns nothing")
	await Kit.close(self, m)


func test_ordinary_court_hooks_up_the_drawing_and_skips_match_credit() -> void:
	var o := _offer("shadow")
	o.headless = false
	var count := int(Save.get_value("duel_matches_played",0))
	var m := Kit.start(self, o)
	var ci: CasterInput = m.inputs[0]
	ci.human = false
	ci.frame_clock = true
	ci.cam.frame_clock = true
	if t.check(m.court.has_node("CastRecord") and await Kit.fight(self,m), "the court attaches its own ink observer"):
		var teacher := m.court.get_node("RivalLesson") as Tutor
		if await _wait_for_example(m,"shadow"):
			await get_tree().process_frame
			if t.check(is_instance_valid(teacher.card), "one visible example starts a practice card"):
				t.check(teacher.card.path.size()>=3 and teacher.card.size.x>0 and
					teacher.card.mouse_filter==Control.MOUSE_FILTER_IGNORE, "the hint never takes the pen")
			await _answer(m,"shadow")
			await get_tree().process_frame
			t.check(not is_instance_valid(teacher.card), "no lingering prompt after a clean reply")
	m.forfeit(0)
	t.eq(int(Save.get_value("duel_matches_played",0)), count, "a lesson never spends a first-match caption")
	await Kit.close(self,m)
