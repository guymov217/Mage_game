extends "res://tests/dark_floor_kit.gd"
const ID := "blood_hound"
const ORDER := "blood+beasts"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has('cut') and notes.cut.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"wall","crossing lane")
		foe.airborne = true
		t.eq(offer.call(),"","no trap under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_one_quote_splits_the_base_and_adds_mana_shortfall_only_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.54,5.0)
	var pen: Caster = m.casters[0]
	var before := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ev: CastEvent = c.ev
		var ex := Grammar.extras(ev.spec)
		var price := 1.0
		for k: String in ex.cost_parts:
			price *= float(ex.cost_parts[k])
		var vein := price*12.0/16.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("hound_price",false) and is_equal_approx(ev.spec.mana_cost,price*4.0/16.0),"the hound pays the extra base in mana")
		t.check(is_equal_approx(ev.blood_debt,vein) and is_equal_approx(pen.pool.blood_debt_total-before,vein),"one wet price on the live forearm")
		var dry := ManaPool.new()
		dry.mana = ev.spec.mana_cost*0.4
		t.check(is_equal_approx(dry.spend(ev.spec),vein+ev.spec.mana_cost*0.6) and is_zero_approx(dry.mana),"only the missing mana becomes additional debt")
	await Kit.close(self,m)


func test_the_held_jet_continues_both_shares_of_its_ticket() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.21,5.0)
	var ci := m.court.caster
	var pen: Caster = m.casters[0]
	var c := await cast_pair(m,BOOK[ID],"beam",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var ex := Grammar.extras(c.spec)
		var before := pen.pool.blood_debt_total
		var start := pen.pool.mana
		var ratio := float(ex.beam_blood_per_s)/maxf(0.001,float(ex.beam_mana_per_s))
		await Kit.steps(self,17)
		t.check(start>pen.pool.mana and pen.pool.blood_debt_total>before,"both resources dropped while the beam was held")
		t.check(absf(pen.pool.blood_debt_total-before-(start-pen.pool.mana)*ratio)<0.002,"ticks use the quote exactly once")
	ci.unpress(ci.wand_hand())
	await Kit.close(self,m)


func test_sealing_the_last_wound_breaks_a_live_trail() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("hound")),"a paid splash unfolded a hound"):
			var dog: Node3D = c.pets[0]
			var leg: VoxelPart = c.leg(f)
			leg.bleed = maxf(leg.bleed,0.57)
			await Kit.steps(self,2)
			t.eq(notes.get("scent"),f.get_instance_id(),"the hunted body is real")
			for p: VoxelPart in preload("res://scripts/duel/pairs/life_suture.gd").wounds(f):
				preload("res://scripts/duel/pairs/life_suture.gd").close(p)
			pairs_of(m).touch("life","bolt",leg.global_position)
			await Kit.steps(self,2)
			t.check(notes.has("lost") and dog.route.door.is_empty() and dog.route.scent==0,"no remaining trail or door permit")
			pairs_of(m).touch("psychic","bolt",dog.global_position+UP*0.24)
			t.check(notes.has("scared") and not dog.has_meta(&"raised_by"),"the slot is returned on dismissal")
	await Kit.close(self,m)


func test_one_blood_splash_and_one_bite_share_the_paid_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		f.torso.bleed = 0.72
		if t.check(await until(HZ*3,func():return notes.has("bite")),"the tracker reached a real wounded body"):
			await Kit.steps(self,4)
			t.check(notes.has("cut") and hits.size()==2 and notes.bite.fighter==f,"one mark followed by one bite on its owner")
			var total := 0.0
			for row: Dictionary in hits:
				total += row.h.momentum()
			t.check(total>0.0 and total<=budget+0.001,"the extra bite never spends a second cast")
	await Kit.close(self,m)
