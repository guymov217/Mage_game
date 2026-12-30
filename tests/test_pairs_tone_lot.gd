extends "res://tests/tone_draw_kit.gd"
const ID := "tone_lot"
const ORDER := "sound+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await tone_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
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
		t.eq(offer.call(),"wall","screen a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	tone_seed(m,ORDER,"sound")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ*2,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	tone_audit(ORDER)


func test_a_misleading_colour_still_hums_the_real_school_and_hits_the_enemy() -> void:
	var m := await duel()
	await lane(m,7.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	tone_seed(m,ORDER,"light","bolt",true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		tone_paid(c,ORDER)
		var tones: Dictionary = Tuning.value("combo.chaos.school_tone")
		var notes: Dictionary = c.told
		t.check(c.roll_ids==["sound+light"] and c.hint!="light" and hits.is_empty(),"a real dim tell ahead of the wave")
		t.check(notes.voice=="light" and notes.tone==tones.light[1] and notes.tone!=tones[c.hint][1],"the true tone is independent of the hint")
		t.check(await until(HZ*2,func():return hits.size()==1 and notes.has("pressure")),"the native rolled front made a real contact")
	await Kit.close(self,m)


func test_the_fixed_tone_uses_the_normal_muted_effects_queue_without_touching_an_unrelated_take() -> void:
	var cues := SoundCues.new()
	cues.muted = true
	var tones: Dictionary = Tuning.value("combo.chaos.school_tone")
	var seen := {}
	for id: String in tones:
		var row: Array = tones[id]
		t.check(cues.cues.has(row[0]) and not seen.has(row[1]),"distinct real cue and pitch for "+id)
		seen[row[1]] = true
		cues.schedule_tone("splinter_hum",7,Vector3.ONE,63,float(row[1]))
	cues.schedule("splinter_hum",7,Vector3.ONE,63)
	cues.tick(7)
	t.check(cues.fired.size()==tones.size()+1 and cues.gaps.is_empty(),"real assets, one cue apiece")
	var count := 0
	for q: Dictionary in cues.fired:
		t.check(not q.played and q.frame==7,"muted at the requested frame")
		if q.has("ord_pitch"):
			count += 1
			t.check(seen.has(q.ord_pitch),"requested pitch survived the FX queue")
	t.eq(count,tones.size(),"ordinary cue does not inherit a previous spell's pitch")
	cues.free()


func test_a_real_rune_hums_while_waiting_and_stops_after_retirement() -> void:
	var m := await duel()
	await lane(m,7.21,5.0)
	tone_seed(m,ORDER,"sound","rune")
	var at := foot_of(m.wizard(1).f)+Vector3.FORWARD*3.62
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		t.check(not c.trap.is_empty() and c.sounded==1,"armed waiting rune")
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and c.sounded>1),"an audible warning repeats"):
			t.check(c.signal_at.distance_to(c.trap.at)<0.74 and notes.voice=="sound","repeat is anchored to the actual rune")
			c.retire()
			var old: int = c.sounded
			c.step(0.86)
			t.eq(c.sounded,old,"retired casts stay quiet")
	await Kit.close(self,m)


func test_air_cancels_the_front_before_a_rolled_silence() -> void:
	var m := await duel()
	await lane(m,7.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	tone_seed(m,ORDER,"sound")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.actor.fronts.is_empty(),"native sound body drawn"):
		var notes: Dictionary = c.told
		c.gust(c.actor.fronts[0].at,0.92)
		await Kit.steps(self,HZ)
		t.check(notes.has("dispersed") and hits.is_empty() and not RuneTrap.has_status(f,"silenced"),"no invisible contact after dispersal")
	await Kit.close(self,m)


func test_a_cue_cannot_validate_a_different_price_or_slot_deck() -> void:
	var m := await duel()
	await lane(m,7.6,5.0)
	tone_seed(m,ORDER,"sound")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		tone_paid(c,ORDER)
		var bad: Dictionary = c.ticket.duplicate(true)
		bad.price.total = 0.0
		t.check(not ToneCards.valid(c,bad,false),"reject altered tariff")
		bad = c.ticket.duplicate(true)
		bad.deck.pop_back()
		t.check(not ToneCards.valid(c,bad,false),"reject altered option list")
		t.check(ToneCards.valid(c,c.ticket,false) and c.roll_ids==["sound+sound"],"original paid choice remains a private result")
		t.check(await until(HZ*2,func():return hits.size()==1),"the original paid front remains physical")
	await Kit.close(self,m)
