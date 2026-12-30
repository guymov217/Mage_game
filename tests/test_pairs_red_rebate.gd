extends "res://tests/dark_floor_kit.gd"
const ID := "red_rebate"
const ORDER := "blood+time"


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


func test_only_the_actual_paid_blood_can_rewind_on_a_fresh_enemy_wound() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.92,5.0)
	var target := m.wizard(1).f
	target.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var hits := gravity_hits(m,target,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",target.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var ev: CastEvent = c.ev
		var notes: Dictionary = c.told
		var price := 1.0
		for x: float in ex.cost_parts.values():
			price *= float(x)
		var health := price*12.0/25.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("rebate_price",false) and is_equal_approx(ev.blood_debt,health) and is_equal_approx(ev.spec.mana_cost,price*13.0/25.0),"one health base and the remainder in mana")
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,health),"one charge only")
		if t.check(await until(HZ,func():return notes.has("promised")),"confirmed skin cut"):
			var take: float = c.allowance
			t.check(not notes.has("rebate") and notes.has("opened") and hits.size()==1 and hits[0].h.kind=="cut","a real cut before the rewind")
			if t.check(await until(HZ*2,func():return notes.has("rebate")),"the paid arm received its share"):
				t.check(notes.rebate<=take*0.5+0.0001 and notes.rebate>0.0 and notes.returned_blood>0.0,"bounded arm and measured blood return")
				t.check(not notes.has("time_slow") and ev.mana_after<ev.mana_before and hits.size()==1,"no temporal bubble or second hit")
	await Kit.close(self,m)


func test_a_live_beam_keeps_both_prices_in_the_same_ratio() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.15,5.0)
	var pen: Caster = m.casters[0]
	var c := await cast_pair(m,BOOK[ID],"beam",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var ex := Grammar.extras(c.spec)
		var debt := pen.pool.blood_debt_total
		var mana := pen.pool.mana
		var k := float(ex.beam_blood_per_s)/maxf(0.00001,float(ex.beam_mana_per_s))
		await Kit.steps(self,17)
		t.check(pen.pool.mana<mana and pen.pool.blood_debt_total>debt,"both prices continue through the real beam")
		t.check(absf(pen.pool.blood_debt_total-debt-(mana-pen.pool.mana)*k)<0.008,"one proportional split on each tick")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_life_sealing_the_arm_or_chaos_spoils_the_refund() -> void:
	for school: String in ["life","chaos"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,5.93,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("promised")),"a real refund is pending"):
				pairs_of(m).touch(school,"blunt",c.arm.global_position)
				await Kit.steps(self,HZ*2)
				t.check(notes.has("sealed" if school=="life" else "scrambled") and not notes.has("rebate"),school+" stopped the return without undoing the enemy cut")
		await Kit.close(self,m)


func test_a_ward_takes_the_price_and_never_earns_a_refund() -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var owner: Fighter = c.source
		await Kit.steps(self,HZ*2)
		t.check(notes.has("ward") and not notes.has("promised") and not notes.has("rebate"),"a Ward does not open a wound")
		t.check(not owner.has_meta(&"ord_red_time"),"the casting arm leaked no pending claim")
	await Kit.close(self,m)


func test_intercepted_blood_is_paid_once_and_does_not_earn_a_rebate() -> void:
	var m := await lab_match(BOOK.catcher,{"foe":"still","pairs_both_seats":true})
	await lane(m,8.0,5.0)
	var me := m.wizard(0).f
	var other := m.wizard(1).f
	var spot := foot_of(me).lerp(foot_of(other),0.23)
	var sentry := await cast_pair(m,BOOK.catcher,"raise",spot)
	if windy_paid(sentry,"catcher","raise") and t.check(not sentry.mitts.is_empty(),"paid shoulder sentry"):
		var state: Dictionary = sentry.told
		var c := await rival_casts(m,BOOK[ID],"bolt")
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty() and c.ev.blood_debt>0.0,"one real paid blood needle"):
			var p: SolidPieces.Piece = c.thrown[0]
			var first := p.id
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return p.has_meta(&"catcher_hold")),"the real needle reached the sentry"):
				c.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold") and not other.has_meta(&"ord_red_time"),"retire only the former caster's claim")
				t.check(await until(HZ,func():return state.get("sent_back",-1)==first),"the same shot returned")
				t.check(p.caster==me and not notes.has("promised") and not notes.has("rebate"),"interception cannot earn money back")
	await Kit.close(self,m)
