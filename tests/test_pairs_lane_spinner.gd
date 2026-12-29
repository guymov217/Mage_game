extends "res://tests/clutter_kit.gd"
const ID := "lane_spinner"
const ORDER := "animation+air"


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
	await _moving(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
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
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_outer_edge_gets_only_a_transverse_shove() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.8,5.0)
	# A wake needs loose material. Offer a single real bench beside the source.
	var bench := _approach_stock(m.court,foot_of(m.wizard(0).f),Vector3.RIGHT)
	var stock_id := bench.get_instance_id()
	var f := m.wizard(1).f
	# An empty reticle locks the distant ground. Put a real training screen
	# beyond the intended near miss so the shot crosses at torso height.
	var rear := f.torso.global_position.slide(UP)+Vector3.RIGHT*1.17+Vector3.BACK*1.14
	m.court.add_wood_screen(rear,PI*0.5)
	await Kit.steps(self,2)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+Vector3.BACK*1.14)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.prop.get("id",-1)==stock_id and notes.has("lifted"),"the edge runner faces the actual lifted bench")
		var ray: Vector3 = c.ev.aim_dir
		var delta: Vector3 = f.torso.global_position-c.ev.tip
		var gap := delta.slide(ray).length()
		t.check(ray.dot(delta)>0.0 and gap>f.torso.half_ext.z+float(c.cfg.radius_m) and gap<=Tuning.f("combo.spinner.radius_m"),"the body is clear of the bench but inside its wake, gap %s" % gap)
		if t.check(await until(HZ*2,func():return notes.has("swept")),"the slipstream reached the near edge, gap %s with %s" % [gap,notes]):
			var side: Vector3 = notes.sideways
			t.check(side.z<0.0 and is_zero_approx(side.y) and absf(side.z)>absf(side.x),"horizontal motion away from the real line")
			t.check(await until(HZ/4,func():return f.torso.linear_velocity.z < -0.08),"the target physically moved sideways")
			await Kit.steps(self,HZ/2)
			t.check(hits.is_empty() and not notes.has("pressure"),"a near miss never receives the furniture wound")
	await Kit.close(self,m)


func test_earth_braces_the_target_but_leaves_the_prop_real() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.47,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("earth","blunt",f.torso.global_position)
		t.check(await until(HZ*2,func():return hits.size()==1),"a braced opponent still takes the wood")
		t.check(notes.get("braced")==f.get_instance_id() and not notes.has("sideways") and notes.has("pressure"),"earth removes the sideways air payment only")
	await Kit.close(self,m)


func test_necromancy_seizes_the_spinning_body_before_the_crossing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("charges")),"a real straight flight"):
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("necromancy","burn",p.pos)
			t.check(notes.has("seized") and not p.in_flight(),"the physical carrier is gone")
			await Kit.steps(self,HZ)
			t.check(not notes.has("swept") and hits.is_empty(),"no ghost wind after seizure")
	await Kit.close(self,m)


func test_stolen_stock_leaves_no_invisible_shove() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("no_prop") and not notes.has("charges") and not notes.has("swept") and hits.is_empty(),"no stock means neither wind nor body")
	await Kit.close(self,m)


func _iron_chip(m: DuelMatch,at: Vector3) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD
	b.mass = 0.64
	b.gravity_scale = 0.0
	var block := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE*0.136
	block.shape = shape
	b.add_child(block)
	b.set_meta(&"kind","iron")
	m.court.add_child(b)
	b.global_position = at
	b.add_to_group(&"ammo")
	Debris.count(b)
	return b


func test_a_real_rubble_chip_moves_sideways_in_the_charging_wake() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("charges") and not c.thrown.is_empty()),"a paid charge from stock"):
			var p: SolidPieces.Piece = c.thrown[0]
			var axis := p.vel.normalized()
			var side := axis.cross(UP).normalized()
			var chip := _iron_chip(m,p.pos+axis*3.28+side*0.99)
			var ledger: Dictionary = c.chips
			t.check(await until(HZ/2,func():return ledger.has(chip.get_instance_id()) and chip.linear_velocity.dot(side)>0.4),"the outer wake pushes the actual loose piece")
	await Kit.close(self,m)
