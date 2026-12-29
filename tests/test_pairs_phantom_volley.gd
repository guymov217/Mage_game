extends "res://tests/dark_floor_kit.gd"
const ID := "phantom_volley"
const ORDER := "illusion+telekinesis"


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
		t.eq(offer.call(),"rune","moving lane")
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


func test_a_phantom_lift_preserves_each_sample_and_cannot_cause_a_second_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.31,5.0)
	var f := m.wizard(1).f
	var chip := _debris(m,Vector3(-1.57,0.42,5.19))
	var copies := []
	for i in 3:
		var at := Vector3(-1.22+i*0.19,0.41,6.02+i*0.36)
		copies.append({"b":_debris(m,at),"at":at})
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.grips.size()==1 and c.ghosts.size()==3,"one sweep and three images"):
		var notes: Dictionary = c.told
		t.check(chip.has_meta(&"hour_debris") and not chip.visible and not chip.is_in_group(&"ammo"),"the real floor position is empty")
		for q: Dictionary in copies:
			t.check(q.b.visible and q.b.is_in_group(&"ammo") and q.b.global_position==q.at and not q.b.has_meta(&"hour_debris"),"an untouched phantom sample")
		pairs_of(m).touch("light","flash",c._ghost_at(c.ghosts[0]))
		t.check(c.ghosts.is_empty() and c.grips.size()==1,"light left the real grip alone")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("pressure") and chip.visible and chip.is_in_group(&"ammo"),"one wound and the same original returned")
	await Kit.close(self,m)


func test_three_jugglers_have_the_wearers_equipment_and_no_collision() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.91,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.images.size()==3,"three juggling images"):
		for clone: Node3D in c.images:
			t.check(clone._caster==f and not is_instance_valid(clone._light) and clone.find_children("*","CollisionObject3D",true,false).is_empty(),"worn visuals only")
		pairs_of(m).touch("light","flash",c.images[0].global_position)
		t.check(c.images.is_empty() and c.coat>0.0 and c.struck.is_empty(),"the coat is still ready")
	await Kit.close(self,m)
