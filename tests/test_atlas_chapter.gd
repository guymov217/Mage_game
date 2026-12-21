extends "res://tests/duel_a_kit.gd"
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const SLOTS := [Course.KEY,Course.MASTER,"ordan_bestiary","settings","hub_place"]

func _isolate() -> Dictionary:
	var kept := {}
	for k in SLOTS+Course.BOOK:
		kept[k] = Save.get_value(k,{} if k in ["settings","ordan_bestiary"] else "")
	Save.set_value("settings",{"arrive":"court"})
	for k in Course.BOOK:
		Save.set_value(k,0)
	Save.set_value(Course.KEY,"")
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


func test_journal_court_and_storm_shortcuts() -> void:
	var before := _isolate()
	var s := AcademySession.start(self,true)
	await frames(4)
	for keys in [[KEY_F4,KEY_F9],[KEY_F9]]:
		for code in keys:
			await _key(s,code)
		t.check(s.scene is Course and s.scene.beat==11,"reach the letter from the hub")
		await _key(s,KEY_ESCAPE)
	t.eq(Course.checkpoint(),0,"visits do not unlock skipped battles")
	t.eq(Course.resume_chapter(),0,"visits preserve the original F5 destination")
	for i in 3:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	await _key(s,KEY_F5)
	t.check(s.scene is Course and s.scene.beat==11,"storm graduate resumes at letter")
	s.queue_free()
	await frames(2)
	_restore(before)


func test_atlas_bookmarks_and_story_route() -> void:
	var before := _isolate()
	for item in [-1,6,2.5,"4",true,{},null]:
		Save.set_value(Course.BOOK[3],item)
		t.eq(Course.bookmark(3),0,"invalid atlas offset")
	for i in 3:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Course.BOOK[2],3)
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"story")
	t.eq(c.beat,10,"old saves still face the storm")
	c.trial._finish(true)
	var ids := ["rune_snake","rune_snake","star_grain","star_grain","open_tome"]
	for i in ids.size():
		c.press(KEY_ENTER)
		await frames(10)
		t.eq(c.trial.yard.name,"AtlasHall","all five rooms use the atlas hall")
		t.eq(c.trial.room,CreatureDirector.index_of(ids[i]),"bestiary order")
		t.eq(c.trial.activity,["lift","","seal","",""][i],"story order")
		t.check(c.trial.caster.draw_then_aim,"draw then aim available")
		c.trial._finish(true)
		t.eq(Course.bookmark(3),i+1,"local bookmark")
		t.eq(Course.bookmark(2),4,"storm save untouched")
		t.eq(Course.checkpoint(),0,"no unearned battle")
	c.queue_free()
	await frames(2)
	var replay := Course.new()
	add_child(replay)
	replay.start(true,false,-1,"atlas")
	t.eq(replay.beat,11,"direct replay starts at the letter")
	replay.trial._finish(false)
	t.eq(Course.bookmark(3),5,"loss preserves high water mark")
	replay.queue_free()
	await frames(2)
	_restore(before)
