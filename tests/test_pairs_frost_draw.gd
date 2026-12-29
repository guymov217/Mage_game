extends "res://tests/ice_lottery_kit.gd"
const ID := "frost_draw"
const ORDER := "chaos+ice"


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


func test_seeded_slow_bodies() -> void:
	verify_frost_pool(ORDER)


func test_delayed_native_stake_and_paid_tier() -> void:
	var m := await lab_match(BOOK[ID],{"seed":frost_seed(ORDER,"size",true)})
	await lane(m,7.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.waiting and c.thrown.is_empty() and c.hint!="size" and c.true_colour=="size","telegraph before the physical body exists")
		if t.check(await until(HZ,func():return is_instance_valid(c) and not c.thrown.is_empty()),"delayed native launch"):
			paid_frost(c,ORDER)
			var q: SolidPieces.Piece = c.thrown[0]
			t.check(c.settled=="size+ice" and q.school=="chaos" and q.cast==c.cast_id and q.caster==c.source,"Chaos identity on the real stake")
			if t.check(await until(2*HZ,func():return notes.has("stabbed") and not hits.is_empty()),"native growing stake touches flesh"):
				t.check(hits[0].h.kind=="stab" and hits[0].part.part_name==notes.stabbed and hits[0].h.momentum()>0.0,"the struck part receives a stab")
				t.check(notes.get("pressure")==f.get_instance_id() and notes.get("scale_hit",0.0)>0.0,"native scale changes a real victim")
	await Kit.close(self,m)


func test_time_cancels_the_windup_without_a_refund() -> void:
	var m := await lab_match(BOOK[ID],{"seed":frost_seed(ORDER,"size")})
	await lane(m,7.55,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var mana: float = m.casters[0].pool.mana
		pairs_of(m).touch("time","bolt",c.ev.tip)
		t.check(notes.has("rewound") and is_equal_approx(m.casters[0].pool.mana,mana),"Time removes the tell without a refund")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("rolled"),"no late launch")
	await Kit.close(self,m)


func test_fire_thaws_the_live_chaos_body() -> void:
	await thaw_in_flight(ORDER,ID,"size","thawed")
