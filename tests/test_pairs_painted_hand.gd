extends "res://tests/grip_lottery_kit.gd"
const ID := "painted_hand"
const ORDER := "telekinesis+chaos"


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


func test_only_single_contact_payloads_and_honest_paint() -> void:
	verify_grip_pool(ORDER)
	var ids := Cards.pool(Pairs.table(),"bolt",false)
	t.check("blades" in ids and "fire" in ids and "water" not in ids and "sound" not in ids,"no area contact")


func test_paid_blade_palm_rakes_a_real_limb() -> void:
	var m := await lab_match(BOOK[ID],{"seed":grip_seed(ORDER,"blades")})
	await lane(m,7.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_grip(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.lifting and notes.painted=="blades" and c.thrown.is_empty(),"the palm shows its blade before flight")
		if t.check(await until(HZ,func():return is_instance_valid(c) and is_instance_valid(c.actor)),"native Talons actor"):
			t.check(c.actor.source==c.source and c.actor.trial_id==c.trial_id and c.settled=="telekinesis+blades","one source and trial")
			var budget: float = c.budget
			if t.check(await until(2*HZ,func():return notes.get("cuts",0)>=1 and not hits.is_empty()),"physical rake"):
				t.check(hits[0].part.fighter==f and hits[0].h.momentum()>0.0 and hits[0].h.momentum()<=budget,"controlled impulse on a real limb")
	await Kit.close(self,m)


func test_time_fixes_the_palm_without_erasing_it() -> void:
	var m := await lab_match(BOOK[ID],{"seed":grip_seed(ORDER,"blades")})
	await lane(m,6.74,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",c._seat(0))
		t.check(notes.get("time_fixed")=="blades" and c.lifting,"the lifted material survived Time")
		t.check(await until(2*HZ,func():return not hits.is_empty() and notes.get("rolled")=="telekinesis+blades"),"same payload reached the foe")
	await Kit.close(self,m)


func test_arcane_opens_the_hand_before_throw() -> void:
	var m := await lab_match(BOOK[ID],{"seed":grip_seed(ORDER,"fire")})
	await lane(m,6.82,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","bolt",c._seat(0))
		t.check(notes.has("broken") and c.retired,"lift interrupted")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("rolled"),"no late projectile or borrowed fuel")
	await Kit.close(self,m)
