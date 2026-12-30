extends "res://tests/duel_a_kit.gd"

const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Page := preload("res://scripts/ordan/book/book_view.gd")
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
const Trial := preload("res://scripts/ordan/book/scroll_duel.gd")
const Picker := preload("res://scripts/duel/school_picker.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)
	await frames(1)


func _wait(s: AcademySession, mode: String) -> bool:
	for i in 1350:
		if not s._busy and s.state == mode:
			return true
		await get_tree().process_frame
	return false


func _finish(s: AcademySession) -> void:
	if s.ui.book != null:
		s.close_book()
	get_tree().paused = false
	s.queue_free()
	Engine.time_scale = 1.0
	Physique.forced = ""
	await frames(3)


func _earn(ch: int, id: String) -> void:
	Save.set_value(Course.BOOK[ch], Course.pages(ch))
	t.check(Scrolls.decipher(id, Scrolls.pattern(id)), "decipher " + id)


func _challenge_button(view: Page) -> Button:
	for node in view.sheet.get_children():
		if node is Button and node.visible and node.has_meta("scroll_duel"):
			return node
	return null


func test_progress_keeps_four_real_counts_separate() -> void:
	for i in 5:
		Save.set_value(Course.BOOK[i], Course.pages(i))
	Save.set_value(Course.BOOK[5], 2)
	Save.set_value(Course.KEY, Course.route()[14])
	t.eq(Page.scroll_progress(), {"decoded":0,"pages":21,"chapters":5,"beats":23,"trials":14,"encounters":20}, "different denominators, same save")
	Save.set_value(Scrolls.SAVE, {"levitation":true,"animation":1,"light":true})
	Save.set_value(Trial.SAVE, {"light":true,"levitation":1})
	t.check(not Trial.won("light") and not Trial.won("levitation"), "earned chapter and boolean win required")
	t.check(Trial.options("animation").is_empty() and Trial.options("light").is_empty(), "corrupt and future rows cannot start a match")
	t.check(Trial.options("fire").is_empty() and Trial.options("").is_empty(), "no starter or missing scroll")
	t.eq(Page.scroll_progress().decoded,1,"only validated deciphering counts")
	for chapter in Scrolls.PAGES.size():
		for id: String in Scrolls.PAGES[chapter]:
			_earn(chapter, id)
			var plan := Trial.options(id)
			t.check(plan.mode == "bot" and plan.party and plan.school_lab and plan.scroll_trial == id \
				and plan.max_rounds == 1 and plan.school_symbols == [Grammar.school(id).symbol] \
				and plan.arena in DuelMatch.Arenas.SOCIAL, "playable local challenge for " + id)
	t.eq(Page.scroll_progress().decoded,21,"all scrolls can be taken into a court")
	t.eq(Page.scroll_progress().trials,14,"reading never overwrites the free trial checkpoint")


func test_hall_opens_picker_for_earned_partners_and_escape_does_not_pause_twice() -> void:
	_earn(0,"levitation")
	var s := AcademySession.start(self,true,"hub")
	await frames(2)
	await _key(KEY_B)
	var view := s.ui.book as Page
	if not t.check(view != null, "B opens the journal"):
		await _finish(s)
		return
	view._scroll_page(0,0)
	t.check(_challenge_button(view) == null, "earned but undeciphered page")
	view._scroll_page(0,1)
	var play := _challenge_button(view)
	if not t.check(play != null, "the deciphered scroll offers a duel"):
		await _finish(s)
		return
	play.pressed.emit()
	if not t.check(await _wait(s,"duel"), "book to match without a process restart"):
		await _finish(s)
		return
	var m := s.scene as DuelMatch
	var picker := m.court.get_node_or_null("SchoolPicker") as Picker
	t.check(m.bot != null and not m.networked and m.opts.school_lab and m.max_rounds()==1, "one local round against the ordinary bot")
	if not t.check(picker != null and m.has_node("ScrollDuel"), "challenge scope"):
		await _finish(s)
		return
	var bot: Array = m.casters[1].symbols.duplicate()
	picker.open()
	t.eq(picker._available.size(),8,"seven core schools and exactly one unlocked page")
	t.check(picker._tiles["Z"].disabled,"no Lightning before deciphering")
	picker._choose("Z")
	t.eq(picker._choices,["omega"],"keyboard or callback cannot bypass the restriction")
	picker._choose("wave")
	picker._reverse()
	t.eq(picker._choices,["wave","omega"],"reverse order keeps the assigned scroll")
	picker._solo()
	t.eq(picker._choices,["omega"],"one glyph after reversal retains the assigned scroll")
	picker._choose("omega")
	t.eq(picker._choices,["omega","omega"],"same school twice")
	t.eq(picker._forms(), ["bolt", "rune", "raise"], "matching scrolls retain the three floor forms")
	picker._choose("M")
	await _key(KEY_ESCAPE)
	t.check(not picker.visible and not get_tree().paused and not s.ui.paused,"Escape closes the picker and leaves play live")
	t.eq(m.casters[0].symbols,["omega","M"],"player receives both recognizer templates")
	t.eq(m.casters[1].symbols,bot,"bot's vocabulary unchanged")
	var lantern := ["bolt", "rune", "raise", "burst", "beam", "wall", "nova", "imbue"]
	t.eq(m.casters[0].forms_allowed, lantern, "Levitation then Fire opens all eight Lantern forms")
	t.eq(m.casters[0].forms_allowed, picker._forms(), "same endings as the local school system")
	m.forfeit(1)
	t.check(not Trial.won("levitation"),"no seal for a forfeit")
	t.check(await _wait(s,"hub"),"one round returns to the Academy")
	await _finish(s)


func test_real_pair_release_then_round_victory_marks_only_this_page() -> void:
	_earn(0, "levitation")
	_earn(2, "lightning")
	var prior := Scrolls.record().duplicate()
	var played: Variant = Save.get_value("duel_matches_played", 0)
	var s := AcademySession.start(self,true,"hub")
	await frames(2)
	await _key(KEY_B)
	s._book_to_duel("life")
	t.check(not s._busy and s.ui.book != null,"cannot launch an unread page")
	s._book_to_duel("lightning")
	if not t.check(await _wait(s,"duel"),"the chapter venue opens"):
		await _finish(s)
		return
	var m := s.scene as DuelMatch
	var picker := m.court.get_node_or_null("SchoolPicker") as Picker
	var panel := m.get_node_or_null("ScrollDuel") as Trial
	if not t.check(panel != null and picker != null, "school challenge loaded"):
		await _finish(s)
		return
	picker.open()
	picker._choose("omega")
	picker._reverse()
	picker.close()
	t.eq(m.casters[0].symbols,["omega","Z"],"reverse order from the recommended scroll")
	# Freeze the opponent's decisions for this one outcome test. The bow,
	# recognition, payment, projectile and the round loss still run normally.
	m.bot.set_physics_process(false)
	t.check(await Kit.fight(self,m),"bow")
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self,36)
	await draw(m.court,stroke("omega","bolt",0.25,0.08,54,{"symbols":["omega","Z"],"comma_s":0.6}))
	var player: Caster = m.casters[0]
	t.check(not panel.cast and player.charge != null,"a charge is not a cast")
	var foe := m.wizard(1).f
	t.check(player.fire({"point":foe.torso.global_position}),"release after aim")
	t.check(panel.cast and not Trial.won("lightning"),"payload paid for and launched, victory still required")
	Kit.both_hands_off(foe)
	t.check(await Kit.wait_phase(self,m,"match_over",900) and m.winner==0,"the match engine actually awarded a win")
	t.check(await _wait(s,"hub"),"returned to the hall")
	await _finish(s)
	Save.load_save()
	t.check(Trial.won("lightning") and not Trial.won("levitation"),"one personal stamp survives reload")
	t.eq(Scrolls.record(),prior,"no changes to previous deciphering")
	t.eq(Save.get_value("duel_matches_played",0),played,"no competitive or ordinary duel progress")
