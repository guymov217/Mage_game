extends "res://tests/dark_floor_kit.gd"
const ID := "water_hammer"
const ORDER := "water+sound"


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


func test_the_wet_hit_and_shock_use_one_paid_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.66,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(2*HZ,func():return notes.has("soles") and hits.size()>=2),"the jet was followed by a grounded clap"):
			t.check(hits[0].part==notes.washed and hits[1].part==notes.soles and notes.soles.fighter==f,"the same real target was soaked and lifted")
			t.check(hits[1].h.velocity.y>0.0 and notes.has("dazed") and not notes.has("silenced"),"the secondary impulse travelled up through one daze")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=budget+0.001,"the shock was already paid for")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==2 and c.lips.size()==1,"the same wet feet cannot retrigger it")
	await Kit.close(self,m)


func test_air_preserves_the_wet_jet_and_cancels_its_concussion() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.32,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pool")),"water reached the floor"):
			pairs_of(m).touch("air","bolt",notes.pool)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("dispersed") and not notes.has("soles") and hits.size()==1,"air took the pressure after the real jet struck")
			t.check(pairs_of(m).water_floor.wet_at(notes.pool),"the water itself remains")
	await Kit.close(self,m)


func test_the_clap_breaks_frozen_water_instead_of_hitting_boots() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.17,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pool")),"the jet made one pool"):
			pairs_of(m).touch("ice","cold",notes.pool)
			if t.check(await until(HZ,func():return notes.has("cracked")),"the frozen deposit broke"):
				t.check(not pairs_of(m).water_floor.wet_at(notes.pool) and hits.size()==1 and not notes.has("dazed"),"the frozen pool did not transmit a second hit")
	await Kit.close(self,m)


func test_nova_through_the_foes_remote_pool_silences_instead_of_dazing() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,3.38,5.0)
	var f := m.wizard(1).f
	var pool: Dictionary = pairs_of(m).water_floor.lay(foot_of(f),0.71,4.37)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("silenced")),"Nova found the existing pool"):
			t.check(not pool.is_empty() and RuneTrap.has_status(f,"silenced") and not notes.has("dazed"),"no second control was stacked")
			await Kit.steps(self,ceili(Tuning.f("sound.nova_silence_s")*Tuning.f("combo.payload_share")*HZ)+7)
			t.check(not RuneTrap.has_status(f,"silenced"),"the shared Nova silence ended")
	await Kit.close(self,m)
