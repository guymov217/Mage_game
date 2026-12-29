extends "res://tests/dark_floor_kit.gd"
const ID := "false_weight"
const ORDER := "telekinesis+illusion"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func _debris(m: DuelMatch, at: Vector3) -> Breakable.Piece:
	var b := Breakable.Piece.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.23, 0.22, 0.25)
	var solid := CollisionShape3D.new()
	solid.shape = box
	b.add_child(solid)
	b.mass = 0.81
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	b.freeze = true
	b.position = at
	m.court.add_child(b)
	b.global_position = at
	b.add_to_group(&"ammo")
	Breakable.pieces.append(b)
	return b


func test_arcane_breaks_the_loan_and_leaves_the_original_chunk() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var chip := _debris(m,Vector3(-1.57,0.42,5.19))
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and chip.has_meta(&"hour_debris"),"real loan"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","bolt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("disarmed") and hits.is_empty() and not notes.has("pressure"),"no shrapnel impact after interruption")
		t.check(chip.visible and chip.is_in_group(&"ammo") and not chip.has_meta(&"hour_debris"),"original released once")
	await Kit.close(self,m)


func test_no_rubble_leaves_the_impact_floor_and_a_real_shove() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not hits.is_empty()),"a bare hand still reaches him"):
			t.check(not notes.has("gripped") and notes.has("paid_off") and hits.size()==1,"one shove, no conjured mass")
			t.check(is_equal_approx(hits[0].h.momentum(),Tuning.f("combo.min_body_impact")),"exact hand floor")
	await Kit.close(self,m)


func test_a_reserved_sample_is_never_lifted() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var chip := _debris(m,Vector3(-1.57,0.42,5.19))
	chip.set_meta(&"water_globe",771)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(not c.told.has("gripped") and chip.visible and chip.get_meta(&"water_globe")==771 and not chip.has_meta(&"hour_debris"),"a second owner never moves this piece")
	await Kit.close(self,m)


func test_the_lighter_decoy_never_changes_the_mass_or_sound_of_the_owned_rock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var chip := _debris(m,Vector3(-1.57,0.42,5.19))
	chip.mass = 4.1
	var page := _debris(m,Vector3(-1.31,0.36,5.82))
	var original := page.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.grips.size()==1,"only one carried piece"):
		var q: Dictionary = c.grips.values()[0]
		var notes: Dictionary = c.told
		t.check(notes.get("gripped")==chip.get_instance_id() and notes.get("borrowed")==page.get_instance_id(),"heavy rock, borrowed book")
		t.check(not c._mask(q.item) and is_equal_approx(q.p.mass_kg,chip.mass) and not chip.visible and notes.get("flight_cue")=="stone_whistle","skin did not change the carrier or its sound")
		pairs_of(m).touch("light","flash",q.p.pos)
		t.check(c._mask(q.item) and notes.has("revealed") and q.p.in_flight(),"Light shows the rock without intercepting it")
		if t.check(await until(HZ,func():return not hits.is_empty()),"real impact"):
			t.check(hits.size()==1 and is_equal_approx(hits[0].h.mass_kg,chip.mass) and notes.get("released")==chip.get_instance_id(),"the same mass returns")
			t.check(page.global_position==original and page.is_in_group(&"ammo") and chip.is_in_group(&"ammo"),"no duplicate or displaced book")
	await Kit.close(self,m)


func test_three_real_nova_loans_still_share_one_enemy_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.23,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var pieces := []
	for j in 3:
		pieces.append(_debris(m,foot_of(m.wizard(0).f)+Vector3(1.59+j*0.24,0.44,0.42-j*0.48)))
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		t.check(c.grips.size()==3 and c.ghosts.is_empty(),"three independent objects")
		await Kit.steps(self,HZ)
		t.eq(hits.size(),1,"a victim cannot be triple billed")
		for chip: Breakable.Piece in pieces:
			t.check(not chip.has_meta(&"hour_debris"),"each grip was released")
	await Kit.close(self,m)
