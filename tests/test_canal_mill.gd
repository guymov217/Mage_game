extends "res://tests/campaign_hand.gd"
## Walk to the spinning wheel, aim the real camera through its centre
## line, pay to move it and place the required Wall without changing bank.
const Course := preload("res://scripts/ordan/hub/academy_course.gd")
const Canal := preload("res://scripts/creatures/academy_mystery.gd")


func _open() -> Course:
	var c := Course.new()
	add_child(c)
	c.start(true,false,-1,"garden")
	c.trial.caster.show_placeholder = false
	c.trial.yard.caster.capture_mouse = false
	attach(c.trial)
	for i in 5:
		await get_tree().physics_frame
	return c


func _close(c: Course) -> void:
	release_controls()
	c.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func test_paid_horseshoe_clears_the_actual_earth_wall_aim_from_the_mill_bank() -> void:
	if not t.check(Save._scratch,"isolated story progress"):
		return
	var c := await _open()
	var d := c.trial
	var m: Canal = d.mystery
	t.check(d.glyph("metal")=="horseshoe" and d.caster.symbols.has("horseshoe") and not m.mill_offer(),"ordinary seed lesson")
	await act(d,{"school":"water","aim":m.focus(),"noise":0.0,"size":0.27,"delay":0.54})
	t.eq(m.phase,1,"water reached the seed")
	var stand := Canal.MILL+Vector3(-1.86,0,0.64)
	await act(d,{"toward":stand,"stop":0.13,"timeout":2.7})
	await act(d,{"school":"air","form":"burst","aim":Canal.MILL,"noise":0.0,"size":0.37,"delay":0.37})
	if not t.check(m.phase==2 and m.mill_offer() and m.lesson().wall,"paid burst spins the mill at "+str(d.player())):
		await _close(c)
		return
	var from := d.player()
	await _align(d,Canal.DRAIN,54)
	var blocked := d.yard.magister.aim_hit()
	t.check(blocked.collider==m.mill,"mill obstructs the actual reticle from %s at %s"%[from,blocked.point])
	await act(d,{"school":"metal","aim":Canal.MILL,"noise":0.0,"speed":1.30,"size":0.23,"delay":0.0})
	t.check(m.rail_fraction<0.1,"no instant relocation")
	var moving := false
	for i in 2*Engine.physics_ticks_per_second:
		if m.rail_fraction>=1.0:
			break
		if m.rail_fraction>0.1 and m.rail_fraction<0.9:
			var z := m.mill.global_position.z
			moving = z>Canal.MILL.z and z<Canal.MILL.z+Canal.TRACK
		await get_tree().physics_frame
	if not t.check(moving and m.rail_fraction==1.0,"visible carriage travelled, serial=%d blocked=%s"%[m.rail_serial,m.blocked]):
		await _close(c)
		return
	var ev: CastEvent = d.projectiles.event_for(m.rail_serial)
	t.check(ev!=null and d.caster.events.size()==3 and ev==d.caster.events[2] and ev.spec.subject=="metal"
		and ev.mana_before>ev.mana_after,"one paid bolt")
	t.check(m.phase==2 and m.focus()==Canal.DRAIN and not m.mill_offer() and m.completed<0 and Course.bookmark(1)==0,
		"still need the original wall")
	await _align(d,Canal.DRAIN,54)
	var clear := d.yard.magister.aim_hit()
	t.check(clear.collider!=m.mill and clear.point.distance_to(Canal.DRAIN)<0.5
		and (d.player()-from).slide(Vector3.UP).length()<0.25,"same feet, grate now in sight at "+str(clear.point))
	await act(d,{"school":"earth","form":"wall","aim":Canal.DRAIN,"noise":0.0,"size":0.30,"mana":34.0,"delay":0.18})
	t.check(m.completed>=0.0 and d.caster.events.size()==4 and d.caster.events[3].spec.form=="wall"
		and not d.projectiles._fields.is_empty() and not d.projectiles._fields.back().panels.is_empty(),"real stone panels crossed the ink")
	print("ORDAN_CANAL ",JSON.stringify({"feet":_xyz(from),"obstruction":_xyz(blocked.point),"grate":_xyz(clear.point),
		"metal_cost":ev.mana_before-ev.mana_after,"travel":m.mill.position.distance_to(Canal.MILL),
		"walk_after_air":(d.player()-from).slide(Vector3.UP).length(),"phase":m.phase}))
	await _rest(d,1.7)
	t.check(d.finished and d.victory and Course.bookmark(1)==1 and Course.checkpoint()==0,"one puzzle, no free battle")
	await _close(c)


func _spec(school: String, form := "bolt") -> SpellSpec:
	var spec := SpellSpec.new()
	spec.subject = school
	spec.form = form
	spec.quality = RecognitionResult.Quality.CLEAN
	return spec


func test_mill_rejects_wrong_contacts_stops_for_cover_and_resets_on_home() -> void:
	if not t.check(Save._scratch,"isolated story progress"):
		return
	var c := await _open()
	var d := c.trial
	var m: Canal = d.mystery
	# Fixture for separate boundary checks. Build the visual assembly
	# even here to verify it shares the physical target's transform.
	m._aqueduct()
	var ev := CastEvent.new()
	ev.spec = _spec("metal")
	ev.caster = d.wizard
	ev.mana_before = 60.0
	ev.mana_after = 45.0
	d.projectiles._events[90] = ev
	m.pull_mill(m.mill,ev.spec,90)
	m.hit(0,_spec("water"))
	m.pull_mill(m.mill,ev.spec,90)
	t.check(m.phase==1 and m.rail_serial==0,"no replacing Water or Air")
	m.hit(1,_spec("air","burst"))
	m.pull_mill(m.get_child(0) as Area3D,ev.spec,90)
	ev.mana_after = ev.mana_before
	m.pull_mill(m.mill,ev.spec,90)
	ev.mana_after = 45.0
	ev.spec.copies = 2
	m.pull_mill(m.mill,ev.spec,90)
	t.check(m.rail_serial==0 and m.phase==2,"wrong fixture, unpaid or split")
	ev.spec.copies = 1
	var barrier := StaticBody3D.new()
	barrier.collision_layer = VoxelPart.LAYER_WORLD
	var col := CollisionShape3D.new()
	col.shape = Courtyard._box(Vector3(1.6,1.6,0.32))
	barrier.add_child(col)
	d.add_child(barrier)
	barrier.global_position = Canal.MILL+Vector3.BACK*1.92
	await get_tree().physics_frame
	m.pull_mill(m.mill,ev.spec,90)
	await _rest(d,1.2)
	var partial := m.rail_fraction
	t.check(m.blocked and partial>0 and partial<1 and m._rotor.global_position.is_equal_approx(m.mill.global_position+Vector3.LEFT*0.48),
		"wall stops both the visible wheel and the spell target")
	barrier.queue_free()
	await _rest(d,1.2)
	t.check(not m.blocked and m.rail_fraction==1.0 and m.phase==2 and m.completed<0,"continues after clearing the track, never skips the wall")
	m.wall({"enemy":false,"spec":_spec("earth","wall"),"axis":Vector3.RIGHT,"center":Vector3(-2,0,5),"reach":1.7})
	t.check(not d.finished and m.completed<0,"a remote wall cannot solve the canal")
	c.press(KEY_HOME)
	for i in 12:
		await get_tree().physics_frame
		if is_instance_valid(c.trial) and not c._changing:
			break
	var fresh: Canal = c.trial.mystery
	t.check(not is_instance_valid(m) and fresh.phase==0 and fresh.mill.position==Canal.MILL
		and fresh.rail_serial==0 and not fresh.blocked and Course.bookmark(1)==0,"Home restores the seed, mill and original bank")
	await _close(c)
