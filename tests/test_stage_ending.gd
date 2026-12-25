extends "res://tests/campaign_calm_kit.gd"
## How a room ends (docs/tech/stage_ending.md): the weights, the honest facts, the keys, the skip, the shot and the plates.
const Ending := preload("res://scripts/creatures/trial_ending.gd")
const Page := preload("res://scripts/creatures/ending_page.gd")
const Ink := preload("res://scripts/creatures/creature_ink.gd")
const LANGS := ["en","zh_CN","ru","es","es_419","pt_BR","de","ja","fr","pl","ko","zh_TW","tr","it","uk","th"]


## Ends the room by a spell that lands (or by a defeat), and gives back the ending the view opens.
func _end(d: CreatureDirector, view: View, won := true) -> Ending:
	d.guide.go()
	await _step(0.1)
	if won:
		var spec := SpellSpec.new()
		spec.subject = "fire"
		spec.form = "bolt"
		spec.name = "Fire Lance"
		for a: Creature in d.active.duplicate():
			d.impact(a,"fire","bolt",0.1,a.pos(),d.aim(),"","",0,spec)
			d.defeat(a)
	if not d.finished:
		d._finish(won)
	await frames(2)
	return view.ending


func _until(e: Ending, age: float) -> void:
	for i in 1500:
		if e.age >= age:
			return
		await frames(1)
	t.check(false,"the ending never reached %.1f s" % age)


func test_the_weights_of_an_ending() -> void:
	for row: Array in [[2,"ordinary",1],[3,"boss",2],[6,"boss",2],[7,"ordinary",1],[10,"boss",2]]:
		var c := _room(row[0])
		var e := await _end(c.trial,_screen(c.trial))
		t.eq(e.weight,row[1],"beat %d" % row[0])
		await _until(e,0.0)
		t.eq(e.sheets.size(),row[2],"beat %d: the end of a chapter has its own leaf" % row[0])
		await _until(e,float(e._times.press)+(3.0 if row[2]==2 else 0.1))
		t.check(e.sheets.all(func(one: Dictionary) -> bool: return one.pressed),"beat %d: every page is sealed" % row[0])
		var said := "\n".join(e.on_screen)
		t.check(not said.contains(view_word("Clear")),"no bare word")
		t.check(e.page.title.length()>3 and said.contains(e.page.title) and said.contains(e.page.line),"beat %d: a name and what happened" % row[0])
		if row[2]==2:
			t.check(said.contains(Loc.t(Course.TITLES[Course.STARTS.bsearch(int(row[0])+1)])),"and where the trail goes on")
		await _close(c)
	# Won before: the short form, no leaf.
	Save.set_value(Course.BOOK[0],4)
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"story")
	c.beat = 3
	c.trial.yard.queue_free()
	await frames(2)
	c.open_prepared()
	_ready_room(c)
	var e := await _end(c.trial,_screen(c.trial))
	await _until(e,0.0)
	t.eq(e.weight,"short","a room won before")
	t.eq(e.sheets.size(),1,"and no second seal")
	t.check(float(e._times.beat)+float(e._times.press)<=1.3,"which is over at once")
	t.check(float(Ending.cfg("times").ordinary.press)<=2.0,"an ordinary room takes about two seconds")
	await _close(c)


func view_word(s: String) -> String:
	return View.strings().get(s,s)


func test_the_facts_are_read_from_the_fight() -> void:
	Save.set_value("ordan_bestiary",{})
	var c := _room(2)
	var d := c.trial
	var view := _screen(d)
	d.guide.go()
	await _step(0.3)
	d.clock = 83.0
	var e := await _end(d,view)
	await _until(e,0.0)
	var facts := e.page.facts.map(func(f: Dictionary) -> String: return f.text)
	t.eq(facts,[Loc.t("New page in the bestiary"),"Fire Lance",Loc.t("Not a scratch on you")],"first meeting, the spell, untouched")
	t.eq(e.page.line,Loc.t(Ending.LINES.fire),"and fire is what happened")
	t.eq(e.page.tint,Wizard.school_color("fire"),"sealed in its colour")
	await _close(c)
	# Known, hurt, and something slower than a spell felled it.
	c = _room(2)
	d = c.trial
	view = _screen(d)
	d.guide.go()
	await _step(0.1)
	d.strike(d.active[0],"earth",0.2)
	await _step(0.3)
	t.check(d.tally.hits>0,"a blow that lands is counted")
	d.clock = 83.0
	for a: Creature in d.active.duplicate():
		d.defeat(a)
	await frames(2)
	if not d.finished:
		d._finish(true)
	await frames(2)
	await _until(view.ending,0.0)
	t.eq(view.ending.page.facts.size(),1,"nothing is made up")
	t.check(String(view.ending.page.facts[0].text).begins_with("1:2"),"only the time")
	await _close(c)


## A key as the machine sends it, so that the game knows it is held.
func _real(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func test_a_key_left_from_the_fight_turns_no_page() -> void:
	var c := _room(2)
	var d := c.trial
	var view := _screen(d)
	d.guide.go()
	await _step(0.1)
	_real(KEY_ENTER,true)
	await frames(1)
	var e := await _end(d,view)
	c.press(KEY_ENTER)
	t.check(not c._changing,"pressed as the last blow landed")
	while e.since < float(Ending.cfg("arm_s"))+0.1:
		await frames(1)
	c.press(KEY_ENTER)
	t.check(not c._changing,"still held from the fight")
	_real(KEY_ENTER,false)
	await frames(3)
	await _until(e,float(e._times.keys)+0.02)
	await frames(1)
	t.check("\n".join(e.on_screen).contains("Enter"),"the keys show with the page")
	t.check(e.takes(KEY_ENTER) and e.takes(KEY_HOME),"and work the instant they do")
	for name: String in Ending.cfg("times"):
		var times: Dictionary = Ending.cfg("times")[name]
		t.check(not times.has("beat") or float(times.beat)+float(times.keys)>=float(Ending.cfg("arm_s")),"%s: never shown before they work" % name)
	c.press(KEY_ENTER)
	t.check(c._changing,"a fresh press goes on, with the drawing half done")
	await frames(4)
	await _close(c)


func test_a_click_finishes_the_drawing() -> void:
	var c := _room(3)
	var view := _screen(c.trial)
	var e := await _end(c.trial,view)
	while e.since < float(Ending.cfg("arm_s"))+0.05:
		await frames(1)
	for sheet in 2:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = true
		Input.parse_input_event(tap)
		await frames(3)
		t.check(e.sheets[sheet].pressed,"click %d seals page %d" % [sheet+1,sheet+1])
		tap = tap.duplicate()
		tap.pressed = false
		Input.parse_input_event(tap)
		await frames(1)
	t.check(c.trial.last_cast==null and not c.trial.drawing(),"and draws no spell")
	await _close(c)


func test_a_defeat_leaves_the_page_begun() -> void:
	var c := _room(2)
	var view := _screen(c.trial)
	var e := await _end(c.trial,view,false)
	await _until(e,float(e._times.line)+0.4)
	t.eq(e.weight,"defeat","weight")
	t.check(e.page.kind=="begun" and e.page.share<0.6 and not e.sheets[0].pressed and e.page.facts.is_empty(),"a sketch, no seal, no score")
	var said := "\n".join(e.on_screen)
	t.check(said.contains(Loc.t(Ending.DEFEAT)) and not said.contains(view_word("Defeat")),"it says the page is not finished")
	t.check(said.contains(view_word("Retry")) and c.trial.finished,"and offers another try")
	c.press(KEY_ENTER)
	t.check(c._changing,"at once")
	await frames(4)
	await _close(c)


## The winner is on his feet, whole, in the free part of the screen, and the page never lies over him.
func test_the_shot_holds_the_winner_whole() -> void:
	var was := get_window().size
	for row: Array in [[2,Vector2i(1600,900)],[6,Vector2i(1600,1200)],[12,Vector2i(2560,1080)],[24,Vector2i(1280,800)],[20,Vector2i(1600,900)],[14,Vector2i(1600,1200)]]:
		var beat: int = row[0]
		get_window().size = row[1]
		await frames(2)
		var c := _room(beat)
		var d := c.trial
		var view := _screen(d)
		d.guide.go()
		await _step(0.1)
		if beat == 2:
			d.wizard.f.fall(3.0,true)
			await _step(0.2)
			t.eq(d.wizard.f.state,"down","he was knocked over")
		var e := await _end(d,view)
		await _until(e,float(e._times.camera)+float(e._times.turn)+float(e._times.page)+float(e._times.fly))
		t.check(d.wizard.f.state=="stand" and e._up(),"beat %d: he is up before the page comes" % beat)
		t.check(d.wizard.f.torso.collision_layer==VoxelPart.LAYER_BODY,"beat %d: and as solid as before" % beat)
		var page := e.page_box()
		var size := e._ui.get_viewport_rect().size
		for part: Node3D in d.wizard.f.parts:
			if not is_instance_valid(part) or part.get("severed") == true:
				continue
			var p := e.lens.unproject_position(part.global_position)
			t.check(Rect2(Vector2.ZERO,size).has_point(p),"beat %d: %s is in frame" % [beat,part.name])
			t.check(not page.has_point(p),"beat %d: the page is off his %s" % [beat,part.name])
		t.check(Rect2(Vector2.ZERO,size).encloses(page),"beat %d: the whole page is on the screen %s" % [beat,size])
		await _close(c)
	get_window().size = was


## A real defeat: he lies where he fell, seen from above, whole, and the page is beside him.
func test_the_fallen_one_is_seen_whole_too() -> void:
	var c := _room(6)
	var d := c.trial
	var view := _screen(d)
	d.guide.go()
	await _step(0.3)
	d.wizard.f.die("test")
	for i in 600:
		await frames(1)
		if d.finished:
			break
	t.check(d.finished and not d.victory,"his death ends the room")
	await frames(2)
	var e := view.ending
	await _until(e,1.6)
	t.eq(e.weight,"defeat","weight")
	var size := e._ui.get_viewport_rect().size
	for part: Node3D in d.wizard.f.parts:
		if not is_instance_valid(part) or part.get("severed") == true:
			continue
		var p := e.lens.unproject_position(part.global_position)
		t.check(Rect2(Vector2.ZERO,size).has_point(p) and not e.page_box().has_point(p),"%s is in frame, off the page" % part.name)
	await _close(c)


func test_a_winner_gets_up_however_he_fell() -> void:
	for i in 6:
		var c := _room(2)
		var d := c.trial
		var view := _screen(d)
		d.guide.go()
		await _step(0.1)
		var f: Fighter = d.wizard.f
		f.fall(2.0,true)
		for part: RigidBody3D in [f.torso,f.head]:
			part.linear_velocity = Vector3(cos(i*1.7)*4.0,2.0,sin(i*1.7)*4.0)
			part.angular_velocity = Vector3(sin(i*2.3)*6.0,i%3-1,cos(i*2.3)*6.0)
		await _step(0.25+0.15*(i%3))
		var e := await _end(d,view)
		await _until(e,0.0)
		t.check(e._up() and e.since<1.6,"fall %d: up after %.2f s" % [i,e.since])
		await _step(0.3)
		t.check(e._up() and f.torso.collision_mask!=0,"fall %d: and he stays up, solid" % i)
		await _close(c)


func test_every_creature_has_its_plate() -> void:
	var cfg: Dictionary = Ending.cfg("plate")
	for row: Dictionary in CreatureDirector.encounters():
		Ink._done.clear()
		var one := Ink.plate(row.id,cfg,Ending.cfg("folded"))
		Ink._done.clear()
		var two := Ink.plate(row.id,cfg,Ending.cfg("folded"))
		t.check(one.strokes.size()>25,"%s has a drawing (%d strokes)" % [row.id,one.strokes.size()])
		t.eq(hash(one.strokes),hash(two.strokes),"%s: the same every time" % row.id)
		var out := 0
		for stroke: Dictionary in one.strokes:
			for p: Vector2 in stroke.line:
				out += int(absf(p.x)>0.51 or absf(p.y)>0.51)
		t.eq(out,0,"%s stays on its plate" % row.id)


## Every line of every page in every language stands whole in its box.
func test_the_words_fit_in_sixteen_languages() -> void:
	var before := Loc.code()
	for lang: String in LANGS:
		Loc.apply(lang)
		var names := View.strings()
		var bold := HubFonts.face(true)
		var plain := HubFonts.face(false)
		var lines: Array = Ending.LINES.values()+[Ending.SOLVED,Ending.DEFEAT]
		for text: String in lines:
			t.check(Page.fits(plain,Loc.t(text),Page.LINE_BOX,30,22),"%s: %s" % [lang,Loc.t(text)])
			t.check(lang=="en" or Loc.t(text)!=text,"%s: translated: %s" % [lang,text])
		for text: String in ["New page in the bestiary","Not a scratch on you"]:
			t.check(Page.fits(plain,Loc.t(text),Rect2(0,0,246,50),25,19),"%s: %s" % [lang,Loc.t(text)])
		for text: String in Course.TITLES+["Academy Rector"]:
			t.check(Page.fits(bold,Loc.t(text),Page.NAME_BOX,45,30) and Page.fits(bold,Loc.t(text),Page.NEXT_BOX,31,21),"%s: %s" % [lang,Loc.t(text)])
		for row: Dictionary in CreatureDirector.encounters():
			var name: String = CreatureDirector.creature_name(row.id)
			t.check(Page.fits(bold,names.get(name,name),Page.NAME_BOX,45,30),"%s: %s" % [lang,names.get(name,name)])
		for beat: int in [3,6,10,15,20,24,29,33]:
			var view := View.new()
			var d := CreatureDirector.new()
			view.d = d
			d.set_meta("story_beat",beat)
			t.check(Page.fits(plain,view.closing(),Page.STORY_BOX,30,22),"%s: %s" % [lang,view.closing()])
			view.free()
			d.free()
	Loc.apply(before)
