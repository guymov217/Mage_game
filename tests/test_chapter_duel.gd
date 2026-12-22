extends "res://tests/duel_a_kit.gd"
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Pupil := preload("res://scripts/ordan/hub/chapter_duel.gd")
const Exam := preload("res://scripts/ordan/hub/exam_board.gd")


func _tap(code: Key) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.pressed = down
		get_viewport().push_input(ev)


func _wait(s: AcademySession, state: String) -> bool:
	for i in 1200:
		await frames(1)
		if not s._busy and s.state == state:
			return true
	return t.check(false,"transition to " + state)


func _close(s: AcademySession) -> void:
	s.queue_free()
	await frames(3)
	Physique.forced = ""


func test_footer_hands_enter_to_the_chapter_card_after_the_shatter() -> void:
	var view := preload("res://scripts/creatures/trial_view.gd").new()
	var d := CreatureDirector.new()
	view.d = d
	d.finished = true
	d.victory = true
	d.set_meta("chapter_duel",1)
	d.set_meta("casual_hall",true)
	var advance := view.result_action(true,7,34)
	t.check(view.result_footer(advance).begins_with(advance),"Enter is visible before the panel")
	view._end_age = float(view._view_cfg.panel_delay_s.value)
	t.eq(view.result_footer(advance),"Home   ·   Retry      Esc   ·   Return","only Home and Esc stay in the footer")
	d.remove_meta("chapter_duel")
	t.check(view.result_footer(advance).begins_with(advance),"other room results retain their existing prompt")
	view.free()
	d.free()


func test_offer_only_on_winning_story_endings() -> void:
	var c := Course.new()
	c.chapter_duel_requested.connect(func(): pass)
	c.casual_hall_requested.connect(func(): pass)
	c.mode = "story"
	var ends := []
	for beat in Course.ROOMS.size():
		c.beat = beat
		c.index = Course.ROOMS[beat]
		c.trial = CreatureDirector.new()
		c._record(false)
		t.check(not c.press(KEY_T) and not c.press(KEY_P),"defeat offers no exits into matches")
		c._record(true)
		if c.trial.has_meta("chapter_duel"):
			t.eq(c.trial.get_meta("chapter_duel"),ends.size(),"chapter index on victory")
			ends.append(beat)
		t.eq(c.trial.has_meta("casual_hall"),beat == 6,"casual invitation only at the end of the greenhouse")
		c.trial.free()
	t.eq(ends,[3,6,10,15,20,24,29,33],"eight optional chapter duels")
	t.check(Exam.complete() and not Exam.graduated(),"no duel needed for the story, no seal without the Rector")
	for path in ["","expert","visitors"]:
		c.prepare(true,false,-1,path)
		c.trial = CreatureDirector.new()
		c._record(true)
		t.check(not c.press(KEY_T) and not c.press(KEY_P),"other courses keep their controls")
		c.trial.free()
	c.free()


func test_pupils_use_their_chapter_spells_through_normal_bot_recipes() -> void:
	var symbols := Caster.mvp_symbols()
	var me := {"pos":Vector3.ZERO,"mana":100.0,"can_echo":true}
	var foe := {"pos":Vector3.RIGHT*9,"ward":false,"down":false,"drawing":false}
	var lines := [["fire","air"],["telekinesis","earth","fire"],["fire","water","ice"],
			["ice","earth","telekinesis"],["ice","earth","water"],["fire","earth","water"],
			["ice","fire","earth"],["telekinesis","blades","air"]]
	for ch in lines.size():
		var plan := Pupil.options(ch)
		var rank := BotBrain.tier(Tuning.value("bot.tiers"),plan.bot_tier)
		var pupil := Pupil.new(BotBrain.new(rank,Tuning.value("bot.tactics"),77),ch)
		var caption := Pupil.caption(ch)
		t.check(caption.contains(Loc.t("Optional duel")) and plan.arena in DuelMatch.Arenas.SOCIAL,"visible local choice")
		var shown := []
		for i in 8:
			var move := pupil.attack(me,foe,symbols)
			for glyph: String in move.symbols:
				var school := GlyphBank.school_of(glyph)
				if school not in shown:
					shown.append(school)
			if i == 0 and ch == 2:
				t.eq(move.symbols,["M","wave"],"the storm pupil draws steam in order")
		t.eq(shown,lines[ch],"distinct opening sequence and no unrelated school")
	t.eq(symbols,Caster.mvp_symbols(),"the recognizer vocabulary is intact")


func test_old_bookmark_offer_forfeit_and_resume() -> void:
	Save.set_value(Course.BOOK[0],3)
	var s := AcademySession.start(self,true)
	s._league_address = ""
	await frames(3)
	_tap(KEY_F5)
	if await _wait(s,"course"):
		var c := s.scene as Course
		t.eq(c.beat,3,"old saves still open the mixed lesson")
		t.check(not c.press(KEY_T),"no early shortcut before victory")
		c.trial._finish(true)
		t.eq(Course.bookmark(0),4,"the chapter saves before the offer")
		_tap(KEY_T)
		_tap(KEY_ENTER)
		if await _wait(s,"duel"):
			var m := s.scene as DuelMatch
			t.check(m.bot.brain is Pupil and not m.rector and not m.networked,"a local pupil, once")
			t.check(m.max_rounds()==1 and m.rounds_to_win()==1 and m.opts.arena=="library","one library round")
			t.eq(m.casters[0].symbols,Caster.mvp_symbols(),"all seven player schools remain available")
			await s.back_to_academy()
			t.eq(Course.bookmark(0),4,"forfeit cannot erase the chapter")
			_tap(KEY_F5)
			if await _wait(s,"course"):
				t.eq(s.scene.beat,4,"return at the dry canal")
	await _close(s)


func test_hall_requires_configuration_and_an_explicit_connection() -> void:
	Save.set_value(Course.BOOK[1],Course.pages(1)-1)
	var s := AcademySession.start(self,true)
	s._league_address = ""
	await frames(3)
	await s.enter_course(false,-1,"garden")
	s.scene.trial._finish(true)
	t.check(not s.scene.press(KEY_P),"offline play never offers an unreachable portal")
	_tap(KEY_ENTER)
	await frames(10)
	t.check(s.state=="course" and s.scene.beat==7,"Enter goes on without a duel")
	_tap(KEY_ESCAPE)
	if await _wait(s,"hub"):
		s._league_address = "127.0.0.1"
		Save.set_value(Course.BOOK[1],Course.pages(1)-1)
		await s.enter_course(false,-1,"garden")
		s.scene.trial._finish(true)
		_tap(KEY_P)
		if await _wait(s,"hub"):
			var hub := s.scene as AcademyHub
			t.check(hub._on_dais=="ranked" and hub.daises.ranked.spot.enabled and hub.queued=="",
					"P leads to a usable door without connecting or joining a queue")
			t.eq(Course.bookmark(1),Course.pages(1),"visiting the hall keeps the chapter")
	await _close(s)


func test_last_pupil_never_replaces_the_rector() -> void:
	for ch in Course.BOOK.size():
		Save.set_value(Course.BOOK[ch],Course.pages(ch)-int(ch==7))
	var s := AcademySession.start(self,true)
	await frames(3)
	await s.enter_course(false,-1,"story")
	s.scene.trial._finish(true)
	_tap(KEY_T)
	if await _wait(s,"duel"):
		t.check(not s.scene.rector and s.scene.bot.brain is Pupil,"optional eighth pupil")
		await s.back_to_academy()
		t.check(Exam.complete() and not Exam.graduated(),"a practice round cannot award a seal")
		_tap(KEY_F5)
		if await _wait(s,"duel"):
			t.check(s.scene.rector,"F5 still opens the Rector")
	await _close(s)
