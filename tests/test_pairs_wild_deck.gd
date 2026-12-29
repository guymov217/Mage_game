extends "res://tests/menagerie_kit.gd"
const ID := "wild_deck"
const ORDER := "chaos+beasts"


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
		t.eq(offer.call(),"burst","two running lines")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_installed_deck_and_tell() -> void:
	verify_pool(ORDER)


func test_empty_and_full_creature_rosters_offer_different_bodies() -> void:
	var cfg: Dictionary = Tuning.value("lab.wild_deck")
	var closed := Cards.pool(cfg,Pairs.table(),"bolt",true,0)
	var guard := Cards.pool(cfg,Pairs.table(),"raise",true,1)
	t.check("earth" in closed and "nature" in guard and "blood" not in Cards.pool(cfg,Pairs.table(),"bolt",true,0,false),"ground attack, live guard, no unpaid wound")
	for id: String in closed:
		t.check(id in Cards.DIRECT and id not in Cards.PACK,"full cap has no new creature")
	for id: String in guard:
		t.check(id in Cards.PACK,"free Raise chooses a summon order")


func test_direct_bite_stays_on_the_impacted_part_at_the_cap() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"earth",0)})
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	# Reserve the same quota slots the court counts, without letting a
	# different spell attack the witness during this one-contact test.
	for i: int in Tuning.i("duel.max_summons"):
		var reservation := Node.new()
		reservation.set_meta(&"raised_by",owner.get_instance_id())
		m.court.add_child(reservation)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_book(c,ORDER)
		t.check(c.settled=="earth+beasts" and c.ticket.stock==0 and c.plays.size()==1,"one direct attack")
		var notes: Dictionary = c.told
		var budget: float = c.budget
		var both := await until(2*HZ,func():return hits.size()>=2)
		if not both:
			print("RESERVED_FANG hits=",hits.size()," marks=",notes.keys()," budget=",budget)
		if t.check(both,"native impact and a reserved tooth"):
			t.check(notes.get("fang")==hits[0].part and hits[1].part==hits[0].part and hits[1].h.kind=="cut","the tooth belongs to this exact limb")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=budget+0.001 and not notes.has("summon"),"one ticket, no third creature")
	await Kit.close(self,m)


func test_a_blood_body_pays_one_wound_before_it_hunts() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"blood")})
	await lane(m,5.17,5.0)
	var before: float = m.casters[0].pool.blood_debt_total
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_book(c,ORDER)
		var ex := Grammar.extras(c.spec)
		var debt: float = m.casters[0].pool.blood_debt_total-before
		t.check(c.settled=="blood+beasts" and ex.get("hound_price",false) and c.ev.wound_bleed>0.0,"a real split-price draw")
		t.check(is_equal_approx(debt,float(ex.blood_price)) and is_equal_approx(debt,c.ev.blood_debt),"a single debt receipt")
		var notes: Dictionary = c.told
		f.torso.bleed = 0.62
		t.check(await until(3*HZ,func():return notes.has("bite") and hits.size()>=2),"hound followed the first attack")
		t.check(notes.has("cut") and notes.get("bite")!=null and notes.bite.fighter==f,"the blood trail belongs to the bitten opponent")
	await Kit.close(self,m)


func test_the_rolled_shot_rewinds_before_contact() -> void:
	var m := await lab_match(BOOK[ID],{"seed":card_seed(ORDER,"earth")})
	await lane(m,7.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"the rolled rock is in flight"):
		var q: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var paid: float = m.casters[0].pool.mana
		t.check(q.school=="chaos","a direct Chaos body keeps its identity")
		pairs_of(m).touch("time","bolt",q.pos)
		t.check(notes.has("rewound") and not q.in_flight() and is_equal_approx(m.casters[0].pool.mana,paid),"Time removes the live shot without a refund")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("summon"),"no delayed victim or hatch")
	await Kit.close(self,m)
