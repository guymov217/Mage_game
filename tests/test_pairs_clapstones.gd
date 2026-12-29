extends "res://tests/dark_floor_kit.gd"
const ID := "clapstones"
const ORDER := "telekinesis+sound"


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
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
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


func _two(m: DuelMatch) -> Array:
	var a := foot_of(m.wizard(0).f)
	return [_debris(m,a+Vector3(1.24,0.41,0.62)),_debris(m,a+Vector3(1.34,0.41,-0.62))]


func test_two_physical_pieces_pay_opposite_impulses_and_one_daze() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.64,5.93)
	var f := m.wizard(1).f
	var pieces := _two(m)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cast: int = c.cast_id
		t.check(pieces[0].has_meta(&"hour_debris") and pieces[1].has_meta(&"hour_debris"),"two distinct exclusive leases")
		if t.check(await until(HZ,func():return hits.size()>=2),"two live stones met"):
			var a: HitEvent = hits[0].h
			var b: HitEvent = hits[1].h
			t.check(hits[0].part==hits[1].part and hits[0].part==notes.clapped and hits[0].part.fighter==f,"both sides meet the same live target")
			t.check((a.velocity*a.mass_kg+b.velocity*b.mass_kg).length()<0.01 and a.point.distance_to(b.point)>0.05,"opposing impulses on two separate faces")
			t.check(a.get_meta(&"clap_side",-1)==0 and b.get_meta(&"clap_side",-1)==1,"two native face markers")
			# Group the same landed event twice in a detached queue. No
			# drain or world registration, so the live fighter takes no extra hit.
			var same := HitQueue.new()
			for i in 2:
				same.push(a,f,hits[0].part,a.momentum(),a.point,cast,a.velocity)
			t.check(same.size()==1 and is_equal_approx(float(same._q[0].J),2.0*a.momentum()),
				"same-face impulses from one cast still merge")
			same.free()
			t.check(notes.has("daze_s") and not RuneTrap.has_status(f,"silenced"),"a daze without a silence")
			for piece: Breakable.Piece in pieces:
				t.check(piece.is_in_group(&"ammo") and not piece.has_meta(&"hour_debris"),"each real piece is released")
	await Kit.close(self,m)


func test_one_borrowable_piece_means_two_weak_palms() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.52,5.93)
	var p := _debris(m,foot_of(m.wizard(0).f)+Vector3(1.19,0.51,0.62))
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("daze_s")),"the empty hand still clapped"):
			t.check(notes.has("palms") and notes.daze_s<0.25 and p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris"),"no one-sided charge or stolen piece")
	await Kit.close(self,m)


func test_arcane_returns_both_borrowed_stones_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.02,5.0)
	var pieces := _two(m)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.claps.is_empty(),"active paid hands"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","bolt",c.claps[0].sides[0].at)
		t.check(notes.has("broken") and c.claps.is_empty() and pieces[0].is_in_group(&"ammo") and pieces[1].is_in_group(&"ammo"),"both stones released on interception")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("daze_s"),"no delayed attack remains")
	await Kit.close(self,m)


func test_air_keeps_the_blows_but_removes_the_concussion() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.claps.is_empty(),"approaching hands"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.claps[0].at)
		t.check(await until(HZ,func():return hits.size()==2),"the physical hits still landed")
		t.check(notes.has("thinned") and not notes.has("daze_s"),"no second pressure after Air")
	await Kit.close(self,m)
