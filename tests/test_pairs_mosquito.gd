extends "res://tests/dark_floor_kit.gd"
const ID := "mosquito"
const ORDER := "beasts+blood"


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
		t.check(await until(HZ*2,func():return notes.has('bite') and notes.bite.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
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
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_no_free_health_from_a_mana_only_drink() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.64,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		me.blood = 82.0
		var notes: Dictionary = c.told
		var before := f.blood
		t.check(is_zero_approx(c.ev.blood_debt),"a full mana tank made no price wound")
		if t.check(await until(3*HZ,func():return notes.has("landed")),"full bug visibly returns"):
			t.check(notes.has("feeding") and notes.has("drank") and notes.has("carrying"),"a real wound supplied the cargo")
			t.check(float(notes.carrying)<=before-f.blood+0.003 and float(notes.carrying)<=Tuning.f("combo.mosquito.store"),"the store cannot exceed observed loss or capacity")
			t.check(not notes.has("refunded") and me.blood<=82.001,"unrelated damage is not a refundable debt")
	await Kit.close(self,m)


func test_a_price_wound_can_recover_only_the_real_carried_share() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.73,5.0)
	var f := m.wizard(1).f
	var ci := m.court.caster
	var pen: Caster = m.casters[0]
	var aim := f.torso.global_position
	# Charging settles the ticket. Begin the drawing on an empty pool
	# and let its normal regeneration and the actual release set the debt.
	pen.pool.mana = 0.0
	pen.pool.last_cast_time = pen.pool.time
	aim_at(m,aim)
	await draw_until(m.court,pen,BOOK[ID],"bolt",func(i: int) -> Stroke:return pair_stroke(m,BOOK[ID],"bolt",0.23,i))
	if t.check(ci.charged(),"drawn insect at the wand"):
		var ticket: CastEvent = pen.charge.ev
		aim_at(m,aim)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if t.check(is_instance_valid(c) and c.ev==ticket and c.ev.blood_debt>0.0 and c.ev.wound_bleed>0.0,"the release cut a real debt wound"):
			var price: float = c.ev.blood_debt
			var notes: Dictionary = c.told
			if t.check(await until(3*HZ,func():return notes.has("refunded")),"the blood returned physically"):
				var back := float(notes.refunded)
				t.check(back>0.0 and back<=price and back<=float(notes.carrying) and back<=float(notes.drank),"bounded by debt, receipt and cargo")
				t.check(not notes.has("spilled"),"no second settlement")
	await Kit.close(self,m)


func test_heal_one_wound_without_disturbing_a_different_cut() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.53,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("feeding")),"straw on original tissue"):
			var p: VoxelPart = notes.feeding
			t.check(p.has_meta(&"blood_finger"),"one owner on the bitten part")
			var other := f.head if p!=f.head else f.torso
			other.bleed = 0.43
			pairs_of(m).touch("life","bolt",p.global_position)
			t.check(not p.has_meta(&"blood_finger") and is_zero_approx(p.bleed+p.artery) and other.bleed>0.0,"only the owned wound closed")
			await Kit.steps(self,HZ)
			t.check(notes.has("healed") and not notes.has("refunded") and not notes.has("landed"),"no phantom delivery")
	await Kit.close(self,m)


func test_a_psychic_swipe_spills_the_return_in_flight() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.54,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("carrying")),"cargo in the air"):
			var bug: Node3D = c.birds[0]
			var p: VoxelPart = notes.feeding
			t.check(not p.has_meta(&"blood_finger") and bug.mode=="home","the wound was released before departure")
			pairs_of(m).touch("psychic","bolt",bug.global_position)
			t.check(notes.has("spilled") and float(notes.spilled)==float(notes.carrying) and not bug.has_meta(&"raised_by"),"all visible cargo was lost")
			await Kit.steps(self,HZ)
			t.check(not notes.has("landed") and not notes.has("refunded"),"no delivery after dismissal")
	await Kit.close(self,m)
