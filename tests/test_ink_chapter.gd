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


func test_ink_shortcut_and_independent_save() -> void:
	var old := _isolate()
	var s := AcademySession.start(self,true)
	await frames(4)
	for key in [KEY_F4,KEY_F10]:
		await _key(s,key)
	if t.check(s.scene is Course and s.scene.beat==16,"journal to vault"):
		t.check(s.scene.trial.mystery != null,"puzzle loaded on entry")
		s.scene.trial._finish(true)
		await _key(s,KEY_ESCAPE)
		t.eq(Course.checkpoint(),0,"no skipped trials")
		t.eq(Course.resume_chapter(),0,"F5 stays at the original chapter")
		await _key(s,KEY_F10)
		t.check(s.scene is Course and s.scene.beat==17,"direct resume at mana leech")
		s.scene.trial._finish(false)
		await _key(s,KEY_ESCAPE)
		t.eq(Course.bookmark(4),1,"losing does not advance")
		for i in 4:
			Save.set_value(Course.BOOK[i],Course.pages(i))
		await _key(s,KEY_F5)
		t.check(s.scene is Course and s.scene.beat==17,"story continues at the leech")
	s.queue_free()
	await frames(3)
	_restore(old)


func test_follow_keeper_to_the_vault() -> void:
	var old := _isolate()
	for item in [-1,6,2.5,"3",false,{},null]:
		Save.set_value(Course.BOOK[4],item)
		t.eq(Course.bookmark(4),0,"invalid entry")
	for i in 3:
		Save.set_value(Course.BOOK[i],Course.pages(i))
	Save.set_value(Course.BOOK[3],4)
	Save.set_value(Course.KEY,"open_tome")
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"story")
	t.eq(c.beat,15,"keeper still trapped in atlas")
	c.trial._finish(true)
	for i in 5:
		c.press(KEY_ENTER)
		await frames(10)
		var d := c.trial
		t.check(d.yard.name=="InkVault" and d.caster.draw_then_aim,"ink vault with aimed casting")
		t.eq(d.activity,["bones","","sluice","",""][i],"assignment")
		t.eq(d.mystery!=null,i in [0,2],"two puzzle steps")
		if i==4:
			t.check(d.active[0].memory.has("vault"),"campaign whale")
		c.trial._finish(true)
		t.eq(Course.bookmark(4),i+1,"chapter bookmark")
		t.eq(Course.checkpoint(),[10,11,11,12,13][i],"only a battle advances the trials")
		t.eq(Course.bookmark(3),5,"atlas still complete")
	c.queue_free()
	await frames(2)
	var replay := Course.new()
	replay.prepare(true,false,-1,"ink")
	t.eq(replay.beat,16,"replay starts with bird")
	replay.free()
	_restore(old)
