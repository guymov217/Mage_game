extends "res://tests/duel_a_kit.gd"
## Real recognizer, charge, projectile flight, area contacts and Wall geometry.
const Course = preload("res://scripts/ordan/hub/academy_course.gd")
var synth:=StrokeSynth.new(7181)

func magic(d:CreatureDirector, school:String, form:String, goal:Vector3) -> void:
	var stroke:=synth.draw({"symbol":Grammar.school(school).symbol,"ending":form,"noise":0.2,"size":0.31,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	d.caster._on_released(stroke,goal)
	if d.yard.caster.charged():
		d.caster.fire({"point":goal,"normal":Vector3.UP})


func _open(mode: String) -> Course:
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,mode)
	c.trial.yard.caster.frame_clock = true
	await frames(15)
	return c


func test_bindery_requires_the_correct_targets_in_order() -> void:
	var before: Variant = Save.get_value(Course.BOOK[0],0)
	var normal := Course.checkpoint()
	Save.set_value(Course.BOOK[0],0)
	var c := await _open("story")
	var d := c.trial
	var m = d.mystery
	t.eq(d.yard.name,"LibraryDuel","library opens")
	magic(d,"earth","bolt",m.PRESS)
	await frames(112)
	magic(d,"water","bolt",m.LAMP)
	await frames(112)
	t.eq(m.phase,0,"wrong school and wrong order are safe")
	magic(d,"fire","bolt",m.LAMP)
	await frames(112)
	t.eq(m.phase,1,"light the lamp")
	magic(d,"earth","bolt",m.PRESS)
	await frames(315)
	t.check(d.finished and d.victory,"recover the page")
	t.eq(Course.checkpoint(),normal,"no battle granted")
	t.eq(Course.bookmark(0),1,"page saved")
	c.press(KEY_ENTER)
	c.press(KEY_ENTER)
	await frames(10)
	t.eq(c.beat,1,"single advance")
	t.eq(c.trial.active.size(),6,"real first wave")
	c.queue_free()
	await frames(2)
	Save.set_value(Course.BOOK[0],before)


func test_garden_uses_cone_and_real_wall_span() -> void:
	var before: Variant = Save.get_value(Course.BOOK[1],0)
	var page := Course.bookmark(0)
	var normal := Course.checkpoint()
	Save.set_value(Course.BOOK[1],0)
	var c := await _open("garden")
	var d := c.trial
	var m = d.mystery
	t.eq(d.yard.name,"Greenhouse","chapter two")
	magic(d,"water","bolt",m.SEED)
	await frames(114)
	t.eq(m.phase,1,"water the seed")
	d.wizard.f.teleport(m.MILL+Vector3(-1.85,-0.3,0))
	await frames(18)
	magic(d,"air","burst",m.MILL)
	await frames(115)
	t.eq(m.phase,2,"air turns the blades")
	magic(d,"earth","wall",Vector3(-2,0,4))
	await frames(175)
	t.eq(m.phase,2,"remote wall cannot clear canal")
	magic(d,"earth","wall",m.DRAIN)
	await frames(310)
	t.check(d.finished and d.victory,"wall across ink stream")
	t.eq(Course.bookmark(1),1,"separate garden save")
	t.eq(Course.bookmark(0),page,"chapter one untouched")
	t.eq(Course.checkpoint(),normal,"no skip")
	c.queue_free()
	await frames(2)
	Save.set_value(Course.BOOK[1],before)


func test_resume_replay_retry_and_isolation() -> void:
	var slots := [Course.KEY,Course.BOOK[0],Course.BOOK[1],Course.MASTER]
	var backup := []
	for slot in slots:
		backup.append(Save.get_value(slot,0))
		Save.set_value(slot,0)
	for malformed in [-1,3.5,99,"2",false,{},null]:
		Save.set_value(Course.BOOK[1],malformed)
		t.eq(Course.bookmark(1),0,"reject corrupt bookmarks")
	Save.set_value(Course.BOOK[0],3)
	var c := await _open("story")
	t.eq(c.beat,3,"resume mixed wave")
	c.trial._finish(true)
	t.eq(Course.hub_stage(),1,"couriers after book")
	c.press(KEY_ENTER)
	await frames(12)
	t.eq(c.trial.activity,"canal","chapter transition")
	c.trial._finish(false)
	c.press(KEY_ENTER)
	await frames(12)
	t.eq(c.beat,4,"loss and retry")
	c.queue_free()
	await frames(2)
	Save.set_value(Course.BOOK[1],2)
	c = await _open("story")
	t.eq(c.beat,6,"boss from bookmark")
	t.eq(c.trial.active[0].memory.anchors.size(),6,"greenhouse boss puzzle")
	c.trial._finish(true)
	t.eq(Course.hub_stage(),2,"butterflies after garden")
	t.eq(Course.checkpoint(),0,"no automatic promotion")
	c.queue_free()
	await frames(2)
	c = await _open("visitors")
	t.eq(c.trial.visitors.alive_count(),2,"both garden visitors")
	c.trial._finish(true)
	t.eq(Course.checkpoint(),0,"side room independent")
	c.queue_free()
	await frames(2)
	c = await _open("expert")
	t.check(c.trial.challenge != null and c.trial.difficulty=="hard","expert encounter")
	c.trial._finish(true)
	t.eq(Course.checkpoint(Course.MASTER),1,"master progress")
	t.eq(Course.checkpoint(),0,"ordinary route independent")
	c.queue_free()
	await frames(2)
	for i in slots.size():
		Save.set_value(slots[i],backup[i])


func _tap(key: Key, shift := false) -> void:
	for down in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.shift_pressed = shift
		ev.pressed = down
		get_viewport().push_input(ev)
	await frames(2)


func _settle(s: AcademySession) -> void:
	for j in 420:
		if not s._busy:
			return
		await frames(1)
	t.check(false,"session transition timeout")


func test_shortcuts_from_hub_and_journal() -> void:
	var old: Variant = Save.get_value(Course.BOOK[1],0)
	Save.set_value(Course.BOOK[1],0)
	var s := AcademySession.start(self,true)
	await _tap(KEY_F4)
	await _tap(KEY_F5,true)
	await _settle(s)
	if t.check(s.scene is Course,"chapter two from the journal"):
		t.eq(s.scene.trial.activity,"canal","shift picks the greenhouse")
		await _tap(KEY_ESCAPE)
		await _settle(s)
		await _tap(KEY_F6)
		await _settle(s)
		t.check(s.scene is Course and s.scene.trial.visitors!=null,"visitor shortcut")
		await _tap(KEY_ESCAPE)
		await _settle(s)
		await _tap(KEY_F7)
		await _settle(s)
		t.check(s.scene is Course and s.scene.trial.challenge!=null,"master shortcut")
		await _tap(KEY_ESCAPE)
		await _settle(s)
		t.check(s.in_hub and s.overlay==null,"back in hub")
	s.queue_free()
	await frames(2)
	Save.set_value(Course.BOOK[1],old)
