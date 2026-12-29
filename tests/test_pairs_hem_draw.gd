extends "res://tests/grip_lottery_kit.gd"
const ID := "hem_draw"
const ORDER := "chaos+telekinesis"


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


func test_body_pool_is_directional() -> void:
	verify_grip_pool(ORDER)
	var ids := Cards.pool(Pairs.table(),"bolt",true)
	t.check("water" in ids and "metal" in ids and "blades" not in ids and "fire" not in ids,"only grip bodies")


func test_water_tows_a_real_hem_and_loses_it_to_a_cut() -> void:
	var m := await lab_match(BOOK[ID],{"seed":grip_seed(ORDER,"water",true)})
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_grip(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.hint!="water" and c.body_id=="water" and not c.thrown.is_empty() and c.thrown[0].school=="chaos","hint and true physical identity")
		if t.check(await until(2*HZ,func():return notes.has("towed") and not hits.is_empty()),"one live drag"):
			var q: Dictionary = c.grips[0]
			t.check(q.f==f and q.cloth.p.fighter==f and q.cloth.lay.is_loose(q.i),"a specific loose cell on the correct body")
			t.check(hits[0].h.school=="water" and hits[0].h.momentum()>0.0,"paid water impact")
			q.cloth.open_cell(q.i)
			await Kit.steps(self,2)
			t.check(notes.has("released"),"losing that precise cell releases the grip")
	await Kit.close(self,m)


func test_no_grip_on_the_wand_or_bare_skin() -> void:
	var m := await lab_match(BOOK[ID],{"seed":grip_seed(ORDER,"metal")})
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	for p: VoxelPart in f.parts:
		var cloth := ClothLayer.surface(p)
		if cloth==null or not cloth.live():
			continue
		for group: Dictionary in cloth.lay.loose.values():
			cloth.open_all(group.cells,false)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(2*HZ,func():return not hits.is_empty() and notes.has("bare")),"metal still strikes the unrobed target")
		await Kit.steps(self,HZ)
		t.check(not notes.has("towed") and not notes.has("caught_hem"),"bare flesh and wand cannot be grabbed")
	await Kit.close(self,m)


func test_paid_blood_dart_rewinds_without_refund() -> void:
	var m := await lab_match(BOOK[ID],{"seed":grip_seed(ORDER,"blood")})
	await lane(m,7.51,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var before: float = m.casters[0].pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if t.check(is_instance_valid(c) and c.spec.form=="bolt" and c.ev.stroke!=null and not c.thrown.is_empty(),"paid Blood carrier"):
		var notes: Dictionary = c.told
		var q: SolidPieces.Piece = c.thrown[0]
		var ex := Grammar.extras(c.spec)
		var debt: float = m.casters[0].pool.blood_debt_total-before
		t.check(debt>0.0 and is_equal_approx(debt,float(ex.blood_price)) and c.ev.wound_bleed>0.0,"one wound on the caster")
		pairs_of(m).touch("time","bolt",q.pos)
		t.check(notes.has("rewound") and not q.in_flight() and is_equal_approx(m.casters[0].pool.blood_debt_total-before,debt),"Time cancels only the body")
		await Kit.steps(self,HZ*2)
		t.check(hits.is_empty() and not notes.has("caught_hem"),"no later drag")
	await Kit.close(self,m)
