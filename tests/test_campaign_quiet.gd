extends "res://tests/campaign_calm_kit.gd"
## After the first chapter only the first story boss shows its next action during combat.


## The fights after the tutorial, each played for a while by the scripted hand and drawn by the real view.
func _watch(beat: int, mode: String, seconds: float) -> void:
	var c := _room(beat,mode)
	var d := c.trial
	var guide: TrialGuide = d.guide
	var view := _screen(d)
	var tag := "%s %d" % [mode if mode!="" else "story",beat]
	var opened := guide.wait
	if mode == "":
		t.eq(opened,TrialGuide.STORY,"%s opens on a line of story" % tag)
		t.check(guide.left<=6.0,"%s: a short one" % tag)
	else:
		t.eq(opened,TrialGuide.NOTHING,"%s begins at once" % tag)
	var heading := ""
	while guide.calm():
		await get_tree().process_frame
		if view.on_screen.size()==2:
			heading = view.on_screen[0]
	if mode == "":
		t.check(heading!="" and view.on_screen==PackedStringArray([heading,Loc.t(View.story(beat))]),"%s: nothing but its name and the story" % tag)
	t.check(_hits==0 and d.clock<0.05,"%s: nobody attacks before that" % tag)
	# (one frame for the view to paint the fight)
	await frames(2)
	var said := {}
	var pot := mode.is_empty() and beat==6
	if pot:
		_check_pot(view)
	var early := Early.new()
	var late := Late.new()
	var n := 0
	while d.clock < seconds and not d.finished:
		var plan := {"wait":0.5}
		if mode == "" and n%3 != 2:
			plan = early.next(beat,d,n,d.clock) if beat<16 else late.next(beat,d,n,d.clock)
		if plan.has("error"):
			plan = {"wait":0.5}
		_note_lines(d,view,said,pot)
		await act(d,plan)
		_note_lines(d,view,said,pot)
		n += 1
	t.check(said.is_empty(),"%s: no words in the fight, found %s" % [tag,said.keys()])
	t.check(guide.plan.is_empty() and guide.line=="" and (pot or view._lesson.is_empty()),"%s: no tutorial or unrelated glyph" % tag)
	await _close(c)


func _check_pot(view: View) -> void:
	var tip := view.pot_tip
	t.check(not tip.is_empty(),"the first story boss shows a step")
	if tip.is_empty():
		return
	var lines := PackedStringArray()
	if tip.has("school"):
		t.check(tip.move == Vector2.ZERO and tip.bolt,"clear shot shows a Bolt, no walking arrows")
		lines.append(TrialGuide.label_of(tip))
	elif tip.get("ask",false):
		t.check(tip.move.is_zero_approx() and not tip.has("school"),"the live observation has no solution glyph")
	else:
		t.check(is_equal_approx(tip.move.length(),1.0),"a blocked shot shows a direction instead of a spell")
	lines.append(tip.goal)
	lines.append("Tab   ·   "+Loc.t("Hold for a hint"))
	t.eq(view.on_screen,lines,"only the current step and how to ask for help")


func _note_lines(d: CreatureDirector, view: View, said: Dictionary, pot: bool) -> void:
	if not d.finished and is_instance_valid(view):
		if pot and not view.pot_tip.is_empty():
			_check_pot(view)
			return
		for line in view.on_screen:
			said[line] = 1


func test_quiet_fights_and_the_first_story_boss_in_chapters_two_to_four() -> void:
	for beat in LATER.filter(func(b: int) -> bool: return b<16):
		await _watch(beat,"",7.0)


func test_no_words_in_the_fights_of_chapters_five_to_eight() -> void:
	for beat in LATER.filter(func(b: int) -> bool: return b>=16):
		await _watch(beat,"",7.0)


func test_no_words_in_the_trials_and_the_master_trials() -> void:
	for index in [0,4,9,19]:
		for mode in ["trials","expert"]:
			Save.set_value(Course.MASTER if mode=="expert" else Course.KEY,Course.route()[index])
			await _watch(0,mode,6.0)


func test_puzzle_rooms_have_no_panel_no_legend_and_no_key_row() -> void:
	for beat in [0,4,7,13,23]:
		var c := _room(beat)
		var d := c.trial
		var view := _screen(d)
		await _step(1.0)
		await frames(2)
		t.check(not d.guide.calm(),"puzzle %d never waits" % beat)
		var page := "\n".join(view.on_screen)
		if d.mystery.teaches():   # (chapter 1: the puzzle's own card says its riddle, test_puzzles_hints; not said twice)
			t.check(d.mystery.riddle() != "" and not page.contains(Loc.t(View.story(beat))),"puzzle %d opens on its riddle alone" % beat)
		else:
			t.check(page.contains(Loc.t(View.story(beat))),"puzzle %d opens on its own line" % beat)
		for old: String in ["LMB",view.word("Academy trials"),view.word("Retry"),Loc.t("Book")]:
			t.check(not page.contains(old),"puzzle %d without '%s'" % [beat,old])
		while d.clock < 8.2:
			await get_tree().physics_frame
		await frames(2)
		t.check(not "\n".join(view.on_screen).contains(Loc.t(View.story(beat))),"puzzle %d: the opening fades" % beat)
		await _close(c)


func test_a_creature_behind_a_shelf_gets_the_mark_and_no_words() -> void:
	# The torn map: both star grains start behind the marked bookcase.
	var c := _room(14)
	var d := c.trial
	var view := _screen(d)
	while d.guide.calm():
		await get_tree().physics_frame
	await _align(d,d.active[0].pos(),60)
	await _step(1.0)
	var size := get_viewport().get_visible_rect().size
	var eye := d.yard.magister.global_position
	var hit: Dictionary = d.projectiles.raycast(eye,view._focus())
	t.check(not hit.is_empty() and hit.get("actor")==null,"the shelf stands between the eye and the creature")
	t.check(not view._seen(view._focus(),size),"so a mark is drawn over it")
	t.check(view.on_screen.is_empty(),"and still no words")
	await _close(c)


func test_tab_answers_while_it_is_held_and_the_room_waits() -> void:
	var c := _room(6)
	var d := c.trial
	var view := _screen(d)
	while d.guide.calm():
		await get_tree().physics_frame
	await _step(1.0)
	_key(KEY_TAB,true)
	await frames(3)
	var clock := d.clock
	t.check(get_tree().paused and d.guide.asking,"the room is paused")
	var page := "\n".join(view.on_screen)
	t.check(page.contains(view._guide().goal) and page.contains(TrialGuide.label_of(view._guide())),"what to do and the glyph's name")
	await frames(120)
	t.eq(d.clock,clock,"no time passes")
	_key(KEY_TAB,false)
	await frames(3)
	t.check(not get_tree().paused and not d.guide.asking and d.clock>clock,"let go and the fight goes on")
	_check_pot(view)
	d.yard.caster.begin(d.yard.caster.wand_hand())
	_key(KEY_TAB,true)
	await frames(2)
	t.check(not get_tree().paused,"never in the middle of a stroke")
	t.check(view.pot_tip.is_empty() and view.on_screen.is_empty(),"the entire drawing area is clear")
	_key(KEY_TAB,false)
	d.yard.caster.cancel("held")
	_key(KEY_TAB,true)
	await frames(2)
	t.check(get_tree().paused,"asked again")
	c.press(KEY_HOME)
	t.check(not get_tree().paused,"a page never turns under the pause")
	await frames(6)
	await _close(c)


func test_first_boss_helps_only_when_walking_stalls() -> void:
	var route := View.Pot.new()
	for i in 24:
		route.track(i*0.1,Vector3.ZERO,true,false)
	t.check(not route.hop,"no jump prompt while reading")
	for i in 16:
		route.track(2.4+i*0.1,Vector3.UP*0.1,true,i%2==0)
	t.check(route.hop,"pushing against a bench reveals jump even with short key taps")
	var s := View.Clue.row("jar_behind","", "earth",Vector3.ZERO,{"via":[Vector3.RIGHT]})
	var remedy := View.Pot.plan(s,{},route.hop)
	t.check(remedy.get("hop",false) and remedy.goal==Loc.t("Press Space to jump over the obstacle or walk around it."),"explain how to get past")
	route.track(4.0,Vector3.RIGHT,true,true)
	t.check(not route.hop,"follow the route again after getting clear")
	route.track(4.1,Vector3.RIGHT,false,true)
	s.via = []
	s.id = "jar"
	t.eq(View.Pot.plan(s,{},true).school,"earth","no movement tip may outlive the blocked shot")


func test_first_boss_shows_the_way_then_the_target() -> void:
	var s := View.Clue.row("root","Tear out a glowing root.","telekinesis",Vector3.ZERO,{"slot":2,"via":[Vector3.RIGHT]})
	var move := View.Pot.plan(s,{})
	t.check(not move.has("school") and move.goal == Loc.t("Follow the arrows to a better place to strike."),"walk before aiming")
	t.eq(View.Pot.direction(s.via,Vector3.ZERO,Vector3.RIGHT),Vector2.RIGHT,"walk right")
	t.eq(View.Pot.direction(s.via,Vector3.ZERO,Vector3.BACK),Vector2.UP,"turn right and now walk forward")
	s.via = []
	var root := View.Pot.plan(s,{})
	t.check(root.school == "telekinesis" and root.goal == Loc.t("Aim low. Hit the root in the gold ring."),"a clear pull")
	s.school = "earth"
	t.eq(View.Pot.plan(s,{"loose":[2]}).goal,Loc.t("Hit the raised root in the gold ring."),"finish the half raised root")
	s.id = "jar_behind"
	s.via = [Vector3.BACK]
	t.eq(View.Pot.plan(s,{}).goal,Loc.t("Follow the arrows to a better place to strike."),"the same words on the way to the jar")
	s.id = "jar"
	s.via = []
	var jar := View.Pot.plan(s,{})
	t.eq(jar.goal,Loc.t("Break the glass around the heart."),"then break the jar")
	for part in ["root","jar","crown","heart","vines"]:
		s.id = part
		var full := View.Pot.plan(s,{})
		var sign := View.Pot.hint(s,full,false)
		t.check(sign.get("ask",false) and not sign.has("school") and sign.goal!=full.goal,
			"discover %s before showing a solution"%part)
		t.eq(View.Pot.hint(s,full,true),full,"no progress gives the same help as Tab")


func test_the_defeat_page_offers_help_after_two_defeats() -> void:
	var offer := Loc.t("Hold for a hint")
	for i in 3:
		var c := _room(6)
		var d := c.trial
		var view := _screen(d)
		await _step(0.2)
		d._finish(false)
		await _step(1.2)
		t.eq("\n".join(view.on_screen).contains(offer),i>=1,"defeat %d" % (i+1))
		await _close(c)
	var last := _room(6)
	last.trial._finish(true)
	t.eq(last.trial.guide.losses,0,"a win clears the count")
	await _close(last)


func test_duels_side_rooms_and_bare_trials_never_wait() -> void:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_drops"),true)
	await _step(0.5)
	t.check(not d.guide.calm() and d.clock>0.45 and d.guide.plan.is_empty(),"a room opened without the course starts at once")
	d.yard.queue_free()
	await frames(2)
