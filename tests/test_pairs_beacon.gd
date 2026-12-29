extends "res://tests/dark_floor_kit.gd"
const ID := "beacon"
const ORDER := "levitation+light"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _lit(m: DuelMatch) -> Node:
	await lane(m,6.35,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("parked") and marks.has("pressure") and f.has_meta(&"ord_beacons")),"paid contact, hanging light, visible victim"):
			return c
	return null


func test_pressure_then_a_rising_light_with_a_real_source_lease() -> void:
	const Reveal := preload("res://scripts/duel/pairs/flare_reveal.gd")
	var m := await lab_match(BOOK[ID])
	var c := await _lit(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var at: Vector3 = c.told.parked
		t.check(c.told.pressure==f.get_instance_id() and c.told.has("contact_flash"),"paid soft contact and flash")
		t.check(Reveal.marked(f) and m.court.can_read_trace(m.wizard(0),m.wizard(1)),"the enemy can read this player's trace")
		if t.check(await until(HZ,func():return not c.gates.is_empty() and c.gates[0].at.y>at.y+0.57),"the orb rose from its contact"):
			t.check(c.glows().size()==1 and c not in m.court.solid.blade_walls,"one light and no lens collision")
	await Kit.close(self,m)


func test_shadow_puts_out_the_light_and_releases_visibility() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _lit(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var here: Vector3 = c.gates[0].at
		c.shade(here,0.38)
		t.check(c.told.has("snuffed") and c.gates.is_empty() and c.glows().is_empty(),"shade removed a real light")
		t.check(not f.has_meta(&"ord_beacons") and not c.Reveal.marked(f),"its lease ended immediately")
	await Kit.close(self,m)


func test_gravity_cancels_the_reveal_before_floor_impact() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _lit(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var light: Dictionary = c.gates[0]
		c.felt("gravity",light.at,0.51,1.0,light.at)
		t.check(c.told.has("dropped") and light.mode=="fall" and light.goal.y<light.at.y,"the light actually fell")
		t.check(c.glows().is_empty() and not f.has_meta(&"ord_beacons"),"no reading while the body drops")
	await Kit.close(self,m)


func test_a_wizard_leaving_the_light_gets_their_trace_back() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _lit(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		t.check(not c.told.has("flash"),"looking level does not blind")
		f.teleport(foot_of(m.wizard(0).f)+Vector3.BACK*1.87,true)
		t.check(await until(HZ,func():return not f.has_meta(&"ord_beacons")),"the reveal belongs to the lit space")
	await Kit.close(self,m)


func test_new_roof_stops_a_beacon_mid_rise() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _lit(m)
	if is_instance_valid(c):
		var lamp: Dictionary = c.gates[0]
		var old: Vector3 = lamp.at
		var roof := StaticBody3D.new()
		roof.collision_layer = VoxelPart.LAYER_WORLD
		var box := BoxShape3D.new()
		box.size = Vector3(1.48,0.137,1.48)
		var shape := CollisionShape3D.new()
		shape.shape = box
		roof.add_child(shape)
		m.court.add_child(roof)
		roof.global_position = old+Vector3.UP*0.57
		await Kit.steps(self,HZ/4)
		t.check(c.told.has("stopped") and lamp.at.y>old.y and lamp.at.y<roof.global_position.y,"the beacon stopped on its original side of new cover")
	await Kit.close(self,m)
