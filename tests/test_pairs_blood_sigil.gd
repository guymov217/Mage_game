extends "res://tests/dark_floor_kit.gd"
const ID := "blood_sigil"
const ORDER := "blood+arcane"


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


func test_one_paid_dart_marks_the_real_part_and_the_next_force_ball_bends_once() -> void:
	var m := await duel()
	await lane(m,8.84,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var notes: Dictionary = c.told
		var ticket := 1.0
		for x: Variant in ex.cost_parts.values():
			ticket *= float(x)
		var health := ticket*12.0/13.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("sigil_price",false) and is_equal_approx(c.ev.blood_debt,health) and is_equal_approx(c.spec.mana_cost,ticket/13.0),"one Blood base and the higher Arcane remainder")
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,health),"one physical payment")
		if t.check(await until(HZ,func():return notes.has("marked")),"a confirmed wet dart left a mark"):
			t.check(hits.size()==1 and hits[0].part==notes.stamped and hits[0].h.kind=="cut" and not f.has_meta(&"ord_sigil"),"the stamp belongs to this shooter and exact wound")
			var second := gravity_hits(m,f,"arcane+blood")
			var b := await cast_pair(m,BOOK["force_press"],"bolt",notes.stamped.global_position+Vector3.RIGHT*0.38)
			if windy_paid(b,"force_press","bolt"):
				t.check(await until(HZ,func():return notes.has("curved")),"real second-order missile steered in flight")
				t.check(notes.has("follow") and notes.follow==notes.get("curved",-1) and b.ev.get_meta(&"unique_pair",-1)==b.cast_id,"same registered projectile and serial throughout the bend")
				t.check(notes.get("release",0)==b.ev.get_instance_id() and not m.wizard(0).f.has_meta(&"ord_sigil"),"only the next paid spell used this mark")
				t.check(is_equal_approx(float(notes.get("speed_before",1)),float(notes.get("speed_after",0))),"turning never buys momentum")
				t.check(await until(HZ,func():return not second.is_empty()),"the curved ball actually hit")
				await Kit.steps(self,5)
				t.check(not is_instance_valid(c) or c.signs.is_empty(),"the arrival burned the mark")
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


func test_water_and_space_remove_a_mark_without_granting_control() -> void:
	for school: String in ["water","space"]:
		var m := await duel()
		await lane(m,6.17,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces([])
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("marked")),"a live mark"):
				pairs_of(m).touch(school,"bolt",notes.stamped.global_position)
				t.check(notes.has("washed") and not m.wizard(0).f.has_meta(&"ord_sigil") and c.signs.is_empty(),"the contact disarmed the next cast")
				t.check(RuneTrap.claim_control(f,0.1) and not notes.has("shutter"),"the mark never changed the victim's inputs")
		await Kit.close(self,m)


func test_paid_guided_beam_keeps_the_players_view_and_can_be_pulled_off_target() -> void:
	var m := await duel()
	await lane(m,7.49,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("marked")),"a living target"):
			var b := await cast_pair(m,BOOK["force_press"],"beam",notes.stamped.global_position+Vector3.RIGHT*0.51)
			if windy_paid(b,"force_press","beam"):
				var original: float = m.inputs[0].cam.yaw
				t.check(await until(HZ/3,func():return float(notes.get("beam_arc",0))>0.0001),"the held shot bends")
				t.check(is_equal_approx(original,m.inputs[0].cam.yaw),"the player's camera did not bend")
				aim_at(m,m.wizard(0).f.torso.global_position+(f.torso.global_position-m.wizard(0).f.torso.global_position).slide(Vector3.UP).normalized().cross(Vector3.UP)*7.0)
				await Kit.steps(self,8)
				t.check(not b.ev.has_meta(&"ord_guided_beam"),"pulling clear ends assistance")
				m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_story_sigil_needs_both_blood_and_the_arcane_premium() -> void:
	for tag: String in ["blood_sigil"]:
		var d := await room("alchemy_toad")
		var a: Creature = d.active[0]
		var c := await cast_at(d,a,BOOK[tag],"bolt")
		if t.check(_story_receipt(c,tag,"bolt"),tag+" real paid story cast"):
			var original: CastEvent = c.ev
			var probe := CastEvent.new()
			probe.mana_before = original.mana_before
			probe.mana_after = original.mana_after
			probe.blood_debt = original.blood_debt
			probe.wound_bleed = original.wound_bleed
			t.check(probe.mana_after<probe.mana_before and probe.blood_debt>0.0 and _split_receipt(c.spec,probe),tag+" both exact shares")
			probe.mana_after = probe.mana_before
			t.check(not _split_receipt(c.spec,probe),tag+" missing premium rejected")
			probe.mana_after = original.mana_after
			probe.blood_debt *= 2.0
			t.check(not _split_receipt(c.spec,probe),tag+" doubled health cost rejected")
			probe.blood_debt = original.blood_debt
			probe.wound_bleed = 0.0
			t.check(not _split_receipt(c.spec,probe) and _story_receipt(c,tag,"bolt"),tag+" the actual wound is required and untouched")
		await shut(d)
