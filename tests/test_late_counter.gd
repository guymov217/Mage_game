extends "res://tests/campaign_hand.gd"
## The first scenario draws at a live moving target. The smaller fixtures
## below isolate the cast identity and the lifetime of a pull across cover.
const Mother := preload("res://scripts/creatures/moth_boss.gd")


func _open(hard := false) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("moth_mother"),true,false,
		AcademySession.saved_look(),"expert" if hard else "")
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	for frame in 5:
		await get_tree().physics_frame
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _arches(cells: Array) -> int:
	var count := 0
	var blue := Mother.Art.COBALT.srgb_to_linear()
	for row: Array in cells:
		var hue: Color = row[1]
		var box: Transform3D = row[0]
		if is_equal_approx(hue.b,blue.b) and is_equal_approx(hue.r,blue.r) and box.basis.y.length()>0.29:
			count += 1
	return count


func test_paid_horseshoe_draws_a_flying_lamp_without_dousing_it() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	t.check(m.has("mother") and d.caster.symbols.has("horseshoe"),"Metal available in Moth Hall")
	t.eq(_arches(Mother.Art.cells(a)),0,"no poles before the impact")
	await act(d,{"school":"metal","aim":func(): return Mother.aim(a),"speed":1.2,"size":0.23,"noise":0.0,"delay":0.04})
	if not t.eq(d.caster.events.size(),1,"one gesture"):
		await _close(d)
		return
	var ev: CastEvent = d.caster.events[0]
	t.check(ev.spec.subject=="metal" and ev.spec.form=="bolt" and ev.mana_before>ev.mana_after,"paid Metal bolt")
	t.check(m.magnet_until==0.0,"no pull at release")
	for i in 2*Engine.physics_ticks_per_second:
		if m.magnet_until>a.age:
			break
		await get_tree().physics_frame
	if not t.check(a.last_part in Mother.FRAME and d.projectiles.event_for(a.last_spell_id)==ev \
			and m.magnet_until>a.age,"swept bolt reached brass, struck "+a.last_part):
		await _close(d)
		return
	var start := a.pos()
	var axis := (d.player()-start).slide(Vector3.UP).normalized()
	var deadline := float(m.magnet_until)
	t.check(absf(deadline-a.age-2.0)<0.018,"two seconds from contact")
	var shown := false
	var speed := 0.0
	for i in 3*Engine.physics_ticks_per_second:
		if a.age>=deadline+0.02:
			break
		if not m.magnet_axis.is_zero_approx():
			speed = maxf(speed,axis.dot(a.torso.linear_velocity))
			if not shown:
				var batch := Mother.Art.cells(a)
				t.check(batch.size()<1300 and _arches(batch)==2,"one pair of poles in the existing batch")
				t.check(axis.dot(m.magnet_axis)>0.97,"moving filings point toward the actual caster")
				shown = true
		await get_tree().physics_frame
	var travel := (a.pos()-start).dot(axis)
	t.check(shown and speed>0.5 and travel>0.60 and travel<2.08,
		"the body travelled toward the player, %.3f m with peak %.3f m/s" % [travel,speed])
	t.check(a.age>deadline and m.magnet_axis.is_zero_approx() and _arches(Mother.Art.cells(a))==0,"expires on time")
	t.check(m.stage==0 and m.pane==0 and not m.half and not m.fell and not d.finished,"still need the pane and Water")
	await _close(d)


func _bolt(a: Creature, serial: int) -> CastEvent:
	var ev := CastEvent.new()
	ev.caster = a.director.wizard
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = "metal"
	ev.mana_before = 65.0
	ev.mana_after = 52.0
	a.director.projectiles._events[serial] = ev
	a.last_spell_id = serial
	a.last_part = "filigree"
	return ev


func _impact(a: Creature) -> void:
	Mother.hit(a,"metal","bolt",0.4,Mother.aim(a),"")


func test_master_cover_breaks_one_pull_and_a_second_hit_cannot_extend_it() -> void:
	var d := await _open(true)
	var a := d.active[0]
	var m := a.memory
	_bolt(a,71)
	a.last_wear = 1.0
	m.gutter_until = a.age+60.0     # (hot glass gives: the frame dents only while the lamp burns low)
	_impact(a)
	var deadline := float(m.magnet_until)
	t.check(m.hard and deadline>a.age and is_equal_approx(m.wear*float(a._whole_cells),0.8),"Master brass dent")
	var wear := float(m.wear)
	_impact(a)
	t.eq(m.wear,wear,"same spell cannot dent twice")
	for i in 10:
		await get_tree().physics_frame
	t.check(not m.magnet_axis.is_zero_approx(),"Master lamp being pulled")
	_bolt(a,72)
	_impact(a)
	t.eq(m.magnet_until,deadline,"fresh shot cannot extend a live pull")
	var wall := StaticBody3D.new()
	var block := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42,4.0,3.0)
	block.shape = shape
	wall.collision_layer = VoxelPart.LAYER_WORLD
	wall.add_child(block)
	d.add_child(wall)
	wall.global_position = Mother.aim(a).lerp(d.player(),0.5)
	for frame in 6:
		await get_tree().physics_frame
	t.check(m.magnet_until<a.age and m.magnet_axis.is_zero_approx(),"new cover interrupts flight control")
	wall.queue_free()
	for frame in 6:
		await get_tree().physics_frame
	t.check(a.age<deadline and Mother._magnet(a).is_zero_approx(),"removing cover cannot restart it")
	await _close(d)


func test_only_single_paid_frame_hits_steer_the_carrier() -> void:
	var d := await _open()
	var a := d.active[0]
	var m := a.memory
	a.last_part = "lantern"
	_impact(a)
	t.eq(m.magnet_until,0.0,"unregistered contact")
	var unpaid := _bolt(a,41)
	unpaid.mana_after = unpaid.mana_before
	_impact(a)
	var chain := _bolt(a,42)
	chain.spec.payload = "air"
	_impact(a)
	var triple := _bolt(a,43)
	triple.spec.copies = 3
	_impact(a)
	_bolt(a,44)
	a.last_part = "moth_04"
	_impact(a)
	t.check(m.magnet_until==0.0 and m.moths.moth_04.torn==1,"a wing still receives the wing reaction")
	_bolt(a,45)
	m.guard_until = a.age+0.25
	_impact(a)
	t.eq(m.magnet_until,0.0,"dousing recovery protected")
	m.guard_until = 0.0
	m.fell = true
	_bolt(a,46)
	_impact(a)
	t.eq(m.magnet_until,0.0,"cannot pull a fallen lantern upright")
	await _close(d)
