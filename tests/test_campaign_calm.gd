extends "res://tests/campaign_calm_kit.gd"
## The tutorial explains, and nobody is hit for reading (docs/tech/campaign_readability.md).


func test_the_opening_card_waits_and_a_stray_click_does_not_begin_the_fight() -> void:
	# The button is already down when the room opens: the click that chose the page before.
	var c := _room(1)
	var d := c.trial
	var guide: TrialGuide = d.guide
	_button(MOUSE_BUTTON_LEFT,true)
	t.eq(guide.wait,TrialGuide.CARD,"the first fight opens on a card")
	t.check(guide.story!="" and guide.idea!="" and guide.plan.get("school","")=="fire","story, creature and glyph")
	await _step(0.4)
	_button(MOUSE_BUTTON_LEFT,false)
	hit_key(KEY_ENTER)
	await _step(1.2)
	t.eq(guide.wait,TrialGuide.CARD,"a click and an Enter left over from the page before do nothing")
	var mana := d.caster.pool.mana
	for i in 3:
		_button(MOUSE_BUTTON_LEFT,true)
		await _step(0.1)
		_button(MOUSE_BUTTON_LEFT,false)
		await _step(0.1)
	t.check(guide.calm() and d.last_cast==null and is_equal_approx(d.caster.pool.mana,mana),"stray clicks cast nothing and cost nothing")
	var from := d.active[0].pos()
	await _step(20.0)
	t.check(guide.calm() and d.clock<0.02 and _hits==0,"no clock and no attack for as long as he reads")
	t.check(d.active[0].pos().distance_to(from)<0.02 and d.active[0].idle_s>19.0,"the drops stay and breathe")
	_button(MOUSE_BUTTON_LEFT,true)
	await _step(0.1)
	for i in 20:
		_motion(Vector2(4,-3))
		await get_tree().physics_frame
	t.check(not guide.calm() and d.drawing() and d.clock>0.0,"a line begun begins the fight, and it is his first glyph")
	await _close(c)


func test_enter_begins_too_and_a_retry_gets_the_short_card() -> void:
	var c := _room(1)
	await _step(1.0)
	hit_key(KEY_ENTER)
	await _step(0.05)
	t.check(not c.trial.guide.calm(),"Enter begins")
	c.trial._finish(false)
	var old := c.trial
	c.press(KEY_ENTER)
	while c._changing or c.trial == old:
		await get_tree().physics_frame
	var guide: TrialGuide = c.trial.guide
	t.check(guide.wait==TrialGuide.CARD and guide.story=="" and guide.idea=="","only the glyph is left on the card")
	guide._learn("cast "+TrialGuide.key_of(guide.plan))
	c.press(KEY_HOME)
	old = c.trial
	while c._changing or c.trial == old:
		await get_tree().physics_frame
	t.check(not c.trial.guide.calm() and c.trial.guide.plan.is_empty(),"nothing once he has cast it")
	await _close(c)


func test_a_new_glyph_is_told_once_while_the_fight_stands_still() -> void:
	var c := _room(1)
	var d := c.trial
	var guide: TrialGuide = d.guide
	await _step(1.0)
	guide.go()
	guide._learn("cast "+TrialGuide.key_of(guide.plan))
	await _step(0.6)
	# A drop in flight, and a new answer to it.
	for a in d.active:
		a.torso.linear_velocity = Vector3(-1.0,2.0,0.5)
	var told := []
	var at := d.active[0].pos()
	while told.is_empty():
		await get_tree().physics_frame
		if guide.wait == TrialGuide.LESSON:
			told.append(TrialGuide.key_of(guide.plan))
			at = d.active[0].pos()
	var clock := d.clock
	t.check(guide.span>=TrialGuide.words(guide.line)/3.0+0.3,"time for a slow reader: %.1f s for '%s'" % [guide.span,guide.line])
	await _step(guide.span-0.05)
	t.check(guide.calm() and d.clock==clock and d.active[0].pos().distance_to(at)<0.02,"nothing moves while it is read")
	await _step(0.1)
	t.check(not guide.calm() and d.clock>clock,"the fight goes on by itself")
	guide._learn("cast "+told[0])
	await _step(0.1)
	t.check(guide.plan.is_empty() or TrialGuide.key_of(guide.plan)!=told[0],"cast once, it is never told again")
	await _close(c)


func test_the_hand_that_shook_is_explained_once() -> void:
	var c := _room(2)
	var d := c.trial
	var guide: TrialGuide = d.guide
	await _step(1.0)
	guide.go()
	d.disrupt("tremor",0.4,0.02)
	await _step(0.05)
	t.check(guide.line!=Loc.t("A hit shook your hand. Redraw."),"an idle hand gets no notice")
	d.yard.caster.begin(d.yard.caster.wand_hand())
	d.disrupt("tremor",0.4,0.02)
	await _step(0.05)
	d.yard.caster.cancel("held")
	await _step(0.05)
	t.check(guide.wait==TrialGuide.LESSON and guide.line==Loc.t("A hit shook your hand. Redraw."),"told when the hand is free")
	await _close(c)


func test_the_plate_lies_beside_the_creature_and_covers_nothing() -> void:
	var size := Vector2(1600,900)
	for box: Rect2 in [Rect2(740,380,120,120),Rect2(500,200,600,420),Rect2(1380,300,180,180),Rect2(30,350,160,200),Rect2(780,440,20,20)]:
		for plate in [Vector2(172,92),Vector2(300,170)]:
			var others: Array[Rect2] = [box,Rect2(box.position+Vector2(0,170),box.size*0.6)]
			var spot := View.place(others,plate,size,0)
			var at := Rect2(Vector2(spot.x,spot.y)-plate*0.5,plate)
			t.check(Rect2(Vector2.ZERO,size).encloses(at),"on the screen")
			for other in others:
				t.check(not at.intersects(other),"%s clear of %s" % [at,other])
			t.check(not at.has_point(size*0.5),"clear of the crosshair")


func test_reading_time_counts_every_script() -> void:
	t.eq(TrialGuide.words("Dry nearby drops before they merge."),6.0,"words")
	t.eq(TrialGuide.words("Fire · Bolt"),2.0,"signs are not words")
	t.check(TrialGuide.words("趁墨滴还没合并，烘干附近的墨滴。")>4.0,"Chinese")
	t.check(TrialGuide.words("หมึกมีชีวิต")>1.5,"Thai")
	t.check(TrialGuide.reading_s("a b c d e f",true)>2.8+0.0 and TrialGuide.reading_s("")==0.0,"at least a slow reader's pace")


## A stranger who reads three words a second, starts a third of a second late and never acts before the end of a line.
func _stranger(beat: int) -> Dictionary:
	var c := _room(beat)
	var d := c.trial
	var guide: TrialGuide = d.guide
	var state := {"unread":0.0,"seen":"","hits":0,"waits":0,"words":0.0}
	var watch := func() -> void:
		var text := ""
		if guide.wait == TrialGuide.CARD:
			text = " ".join([guide.story,guide.idea,TrialGuide.label_of(guide.plan),Loc.t("Start drawing when you are ready."),
				View.controls(guide.plan,false,true,false,false)])
		elif guide.wait == TrialGuide.STORY:
			text = guide.story
		elif guide.line != "":
			text = guide.line+" "+TrialGuide.label_of(guide.plan)
		if text != state.seen:
			state.seen = text
			if text != "":
				state.waits += 1
				state.words += TrialGuide.words(text)
				state.unread = 0.33+TrialGuide.words(text)/3.0
		state.unread = maxf(0.0,state.unread-1.0/120.0)
	var hurt := func(_ev, f: Fighter, _part, _res) -> void:
		if f == d.wizard.f and state.unread > 0.0:
			state.hits += 1
			print("CALM_HIT ",state.unread," ",state.seen)
	d.yard.hits.landed.connect(hurt)
	get_tree().physics_frame.connect(watch)
	var early := Early.new()
	var n := 0
	while not d.finished and d.clock < 60.0:
		await get_tree().physics_frame
		if d.finished:
			break
		if state.unread > 0.0 or guide.wait in [TrialGuide.STORY,TrialGuide.LESSON]:
			continue
		var plan := early.next(beat,d,n,d.clock)
		if guide.wait == TrialGuide.CARD:
			plan = {"school":guide.plan.school,"form":"bolt" if guide.plan.bolt else ("nova" if guide.plan.get("nova",false) else "burst"),
				"aim":d.active[0].pos(),"size":0.3}
		await act(d,plan)
		n += 1
	get_tree().physics_frame.disconnect(watch)
	var out := {"beat":beat,"won":d.victory,"clock":snappedf(d.clock,0.01),"waits":state.waits,"words":state.words,
		"hits_while_reading":state.hits,"hits":_hits,"cells":d.wizard.f.torso.alive_count}
	await _close(c)
	return out


func test_a_slow_reader_is_never_hit_while_he_reads() -> void:
	for beat in [1,2,3]:
		var first := await _stranger(beat)
		print("CALM_READER ",JSON.stringify(first))
		t.eq(first.hits_while_reading,0,"beat %d" % beat)
		t.check(first.waits>=1,"beat %d told him something" % beat)
	Save.reset()
	var once := await _stranger(1)
	Save.reset()
	var twice := await _stranger(1)
	t.eq(once,twice,"the same hand meets the same fight")
