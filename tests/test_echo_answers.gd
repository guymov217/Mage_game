extends "res://tests/campaign_hand.gd"
## The actual Mirror Hall and two possible replies. No hit is injected.
const Echo := preload("res://scripts/creatures/bestiary/wandering_echo.gd")


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("wandering_echo"),true,false,AcademySession.saved_look())
	d.set_meta("story_beat",26)
	d.set_meta("plain",true)     # (the lesson alone; what follows it: test_living_fights.gd)
	d.set_meta("course_step",27)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	await _rest(d,0.18)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _fire_at(d: CreatureDirector, school: String, aim: Variant) -> bool:
	var before := d.caster.events.size()
	await act(d,{"school":school,"aim":aim,"size":0.24,"noise":0.0,"speed":1.36,"delay":0.02})
	if not t.check(d.caster.events.size()==before+1,"real "+school+" stroke"):
		return false
	var ev: CastEvent = d.caster.events.back()
	return t.check(ev!=null and ev.spec.subject==school and ev.spec.form=="bolt"
		and ev.mana_before>ev.mana_after and not ev.spec.backfire,"paid "+school+" Bolt")


func _contact(d: CreatureDirector, a: Creature, school: String) -> bool:
	if not await _fire_at(d,school,func(): return a.part_target("arc")):
		return false
	var b := a.brain as Echo
	t.check(b.pending==d.last_cast and a.last_spell_id<=0,"listening at release, no effect until impact")
	var start := a.pos().y
	for i in 100:
		if a.last_spell_id>0 or not a.alive:
			break
		await get_tree().physics_frame
	var ev: CastEvent = d.projectiles.event_for(a.last_spell_id)
	print("ORDAN_ECHO_HIT ",JSON.stringify({"school":school,"age":a.age,"serial":a.last_spell_id,
		"at":_xyz(a.pos()),"before_y":start,"part":a.last_part,"pending":b.pending!=null}))
	return t.check(a.alive and ev!=null and ev==d.last_cast and a.last_part!="","real ribbon contact")


func test_shadow_closes_the_eye_before_the_copy_then_the_echo_recovers() -> void:
	var d := await _room()
	var a := d.active[0]
	var b := a.brain as Echo
	if await _contact(d,a,"shadow"):
		var until := float(a.memory.get("blind_until",-1.0))
		t.check(b.pending==null and a.memory.get("lost_copy","")=="shadow" and absf(until-a.age-4.0)<0.04,
			"the heard cast is lost on contact for four seconds")
		await _rest(d,1.15)
		var wide := a.pos()+Vector3.BACK*4.5
		await _fire_at(d,"fire",wide)
		t.check(a.age<until and b.pending==null and a.memory.echoes.is_empty(),"cannot copy the next release while blind")
		await _rest(d,until-a.age+0.10)
		await _fire_at(d,"fire",a.pos()+Vector3.BACK*4.5)
		t.check(b.pending==d.last_cast,"hearing resumes after the window")
		await _rest(d,1.12)
		t.check(a.memory.echoes.size()==1 and a.memory.echoes[0].school=="fire" and a.alive and not d.victory,
			"an ordinary return, no stale Shadow and no instant victory")
	await _close(d)


func test_missing_shadow_does_not_stop_a_copy() -> void:
	var d := await _room()
	var a := d.active[0]
	await _fire_at(d,"shadow",a.pos()+Vector3.BACK*4.5)
	await _rest(d,1.14)
	t.check(not a.memory.has("blind_until") and a.memory.echoes.size()==1 and a.memory.echoes[0].school=="shadow",
		"Shadow remains dangerous on a miss")
	await _close(d)


func test_gravity_drops_the_whole_echo_and_its_return_hits_low_cover() -> void:
	var d := await _room()
	var a := d.active[0]
	var b := a.brain as Echo
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	shape.shape = Courtyard._box(Vector3(0.20,1.0,4.0))
	wall.add_child(shape)
	d.add_child(wall)
	wall.global_position = d.player().lerp(a.pos(),0.61)
	wall.global_position.y = 0.50
	await _rest(d,0.04)
	if await _contact(d,a,"gravity"):
		var hit_y := a.pos().y
		var until := float(a.memory.get("low_until",-1.0))
		var shot := {}
		for i in 180:
			for item: Dictionary in d.projectiles._shots:
				if item.enemy:
					shot = item
			if not shot.is_empty():
				break
			await get_tree().physics_frame
		var launch: Vector3 = shot.get("pos",Vector3.INF)
		t.check(b.falling and shot.get("school","")=="gravity" and launch.y<0.44 and launch.y>0.0,
			"Gravity lowers a live copy instead of cancelling it")
		await _rest(d,0.76)
		var last: Vector3 = shot.get("pos",Vector3.INF)
		print("ORDAN_ECHO_LOW ",JSON.stringify({"body_y":a.pos().y,"start_y":hit_y,"from":_xyz(launch),
			"end":_xyz(last),"cover":_xyz(wall.global_position),"remaining":until-a.age}))
		t.check(not shot.is_empty() and not d.projectiles._shots.has(shot) and last.x>=wall.global_position.x-0.01
			and last.x<wall.global_position.x+0.65 and not shot.get("landed",false),"copy stopped on the near side")
		t.check(a.pos().y<hit_y-0.48 and a.pos().y>0.0 and a.torso.gravity_scale>0.99,
			"gravity pulls down the physical body, not just the projectile")
		await _rest(d,until-a.age+1.58)
		print("ORDAN_ECHO_RISE ",JSON.stringify({"at":_xyz(a.pos()),"state":a.memory.state,"lift":a.torso.gravity_scale,
			"alive":a.alive,"dt":a.age-until,"falling":b.falling}))
		t.check(not b.falling and a.alive and a.pos().y>1.08 and a.torso.gravity_scale==0.0,
			"normal orbit lifts it back after four seconds")
	await _close(d)
