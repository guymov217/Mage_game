extends "res://tests/duel_a_kit.gd"
## Story saves and entrances, plus chapter-specific mirror and storm rules.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Tutor := preload("res://scripts/ordan/hub/sky_tutor.gd")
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


func test_astronomy_lesson_and_observatory_shortcut() -> void:
	var before := _isolate()
	var s := AcademySession.start(self,true)
	var hub := s.scene as AcademyHub
	hub.wizard.f.teleport(Vector3(3.65,1.15,-9.55))
	await frames(12)
	for i in 10:
		var ray := hub.astronomy_spot.global_position-hub.magister.global_position
		hub.magister.yaw = atan2(ray.x,ray.z)
		hub.magister.pitch = atan2(ray.y,Vector2(ray.x,ray.z).length())
		hub.magister.place(0.0)
		await frames(1)
	t.check(s.focus==hub.astronomy_spot,"the brass telescope has its own prompt")
	await _key(s,KEY_E)
	if t.check(s.overlay is Tutor,"E opens Lio's lesson"):
		for key in [KEY_2,KEY_ENTER,KEY_1,KEY_ENTER]:
			await _key(s,key)
		t.check(s.scene is Course and s.scene.trial.activity=="frost","lesson opens the dial")
		await _key(s,KEY_ESCAPE)
		await _key(s,KEY_F4)
		await _key(s,KEY_F8)
		t.check(s.scene is Course and s.scene.trial.activity=="frost","journal entry")
		await _key(s,KEY_ESCAPE)
		await _key(s,KEY_F8)
		t.check(s.scene is Course and s.scene.trial.activity=="frost","courtyard entry")
		t.eq(Course.checkpoint(),0,"visits do not unlock skipped battles")
	s.queue_free()
	await frames(2)
	_restore(before)


func test_bookmarks_survive_extension_and_replay() -> void:
	var before := _isolate()
	for item in [-1,8,2.5,"4",true,{},null]:
		Save.set_value(Course.BOOK[2],item)
		t.eq(Course.bookmark(2),0,"bad sky save")
	Save.set_value(Course.BOOK[0],4.0)
	Save.set_value(Course.BOOK[1],3.0)
	t.eq(Course.resume_chapter(),2,"existing greenhouse graduate continues in the sky")
	var course := Course.new()
	add_child(course)
	course.start(true,false,-1,"story")
	t.eq(course.beat,7,"first new page")
	for i in 4:
		t.eq(course.trial.yard.name,"Observatory","the same roof through the chapter")
		t.eq(course.trial.activity,["frost","","prism",""][i],"story order")
		course.trial._finish(true)
		t.eq(Course.bookmark(2),i+1,"local bookmark")
		t.eq(Course.bookmark(1),3,"old garden save untouched")
		t.eq(Course.checkpoint(),0,"no unearned battle")
		if i<3:
			course.press(KEY_ENTER)
			await frames(10)
	t.eq(Course.hub_stage(),3,"new sky celebrations")
	course.queue_free()
	await frames(2)
	var replay := Course.new()
	add_child(replay)
	replay.start(true,false,-1,"sky")
	t.eq(replay.beat,7,"direct replay")
	replay.trial._finish(false)
	t.eq(Course.bookmark(2),4,"loss preserves high water mark")
	replay.queue_free()
	await frames(2)
	_restore(before)


func _mirror_ice(d: CreatureDirector, target: Creature) -> void:
	var point := target.pos()
	var cam := d.yard.magister
	for i in 5:
		var facing := cam.global_position.direction_to(point)
		cam.yaw = atan2(facing.x, facing.z)
		cam.pitch = asin(facing.y)
		cam.place(0.0)
	var sample := StrokeSynth.new(7181).draw({"symbol":Grammar.school("ice").symbol,
			"ending":"bolt","noise":0.2,"size":0.31,"events":true,"hz":120,
			"screen":get_viewport().get_visible_rect().size})
	d.caster._on_released(sample,point)
	if d.yard.caster.charged():
		d.caster.fire({"point":point,"normal":Vector3.UP})


func test_mirror_pivots_land_and_frost_holds_for_an_aimed_stone() -> void:
	var before := _isolate()
	var d := CreatureDirector.open(self,CreatureDirector.index_of("mirror_shard"),true,false,AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	var travel := [0.0,0.0]
	var rise := 0.0
	var radius := 0.0
	for tick in 7 * 120:
		await get_tree().physics_frame
		for i in d.active.size():
			var a := d.active[i]
			var p := a.pos()
			rise = maxf(rise,absf(p.y-a.home.y))
			radius = maxf(radius,Vector2(p.x,p.z).length())
			travel[i] = maxf(travel[i],Vector2(p.x-a.home.x,p.z-a.home.z).length())
	t.check(rise<0.8 and radius<11.6,"both stay at aiming height on the roof, deviation %.2f radius %.2f"%[rise,radius])
	t.check(minf(travel[0],travel[1])>0.6,"both actually pivot %s"%[travel])
	if t.check(d.active.size()==2 and not d.finished,"both still engaged after 7 s"):
		var first := d.active[0]
		_mirror_ice(d,first)
		await frames(96)
		t.check(first.age < float(first.memory.get("facet_frost_until",-1.0)),"aimed Ice Bolt hits")
		var frozen := first.pos()
		await frames(120)
		t.check(first.pos().distance_to(frozen)<0.35,"one second to draw the follow-up")
		# Exercise Earth contact on the non-core face after the aiming window.
		var face := first.part_target("blue")
		d.impact(first,"earth","bolt",0.5,face,d.wizard.tip().direction_to(face),"","blue",42)
		t.check(not d.active.has(first) and d.active.size()==1,"stone contact shatters the frosted mirror")
	d.yard.queue_free()
	await frames(2)
	_restore(before)


func test_mirrors_frost_reflection_and_two_earth_hits() -> void:
	var before := _isolate()
	var d := CreatureDirector.open(self,CreatureDirector.index_of("mirror_shard"),true,false,AcademySession.saved_look())
	await frames(4)
	t.eq(d.active.size(),2,"paired mirrors")
	var a := d.active[0]
	var b := d.active[1]
	t.check(b.stagger>1.0 and a.stagger==0.0,"offset opening")
	d.impact(a,"lightning","beam",0.2,a.pos(),Vector3.RIGHT,"","blue",11)
	t.check(a.memory.has("stored"),"a clear face returns energy")
	d.impact(a,"ice","bolt",0.2,a.pos(),Vector3.RIGHT,"","blue",12)
	t.check(not a.memory.has("stored") and a.memory.facet_frost_until>a.age,"cold interrupts alignment")
	d.impact(a,"lightning","beam",0.2,a.pos(),Vector3.RIGHT,"","blue",13)
	t.check(not a.memory.has("stored"),"no reflection through frost")
	d.impact(a,"earth","bolt",0.5,a.pos(),Vector3.RIGHT,"","blue",14)
	t.eq(d.active.size(),1,"one clean shatter after ice")
	d.impact(b,"earth","bolt",0.2,b.pos(),Vector3.RIGHT,"","blue",15)
	d.impact(b,"earth","bolt",0.2,b.pos(),Vector3.RIGHT,"","blue",15)
	t.check(b.alive and b.memory.cracked,"copies do not bypass a crack")
	d.impact(b,"earth","bolt",0.2,b.pos(),Vector3.RIGHT,"","blue",16)
	await frames(4)
	t.check(d.finished and d.victory,"two independent stone strikes")
	d.yard.queue_free()
	await frames(2)
	_restore(before)
