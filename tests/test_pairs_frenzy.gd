extends "res://tests/dark_floor_kit.gd"
const ID := "frenzy"
const ORDER := "blood+psychic"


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
		foe.facing = PI*0.5
		foe.open_cut = true
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		foe.facing = -PI*0.5
		t.eq(offer.call(),"","avoid spending on an averted face")
		foe.facing = PI*0.5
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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func _step(w: Wizard,dir: Vector3) -> Vector3:
	w.move_world = dir
	var data := w.drive_input()
	w.move_world = Vector3.ZERO
	return Vector3(float(data.get("mx",0.0)),0,float(data.get("mz",0.0))).rotated(UP,w.f.yaw)


func test_split_receipt_and_an_actual_step_change_with_no_aim_or_rest_motion() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.88,5.0)
	var w := m.wizard(1)
	var f := w.f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var pen: Caster = m.casters[0]
	var debt := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var notes: Dictionary = c.told
		var ticket := 1.0
		for x: float in ex.cost_parts.values():
			ticket *= float(x)
		var health := ticket*12.0/14.0*Tuning.f("blood.debt_rate")
		t.check(ex.get("frenzy_price",false) and is_equal_approx(c.ev.blood_debt,health) and is_equal_approx(c.spec.mana_cost,ticket*2.0/14.0),"the expensive psychic tail alone costs mana")
		t.check(is_equal_approx(pen.pool.blood_debt_total-debt,health),"one blood payment")
		if t.check(await until(HZ,func():return notes.has("frenzy") and not hits.is_empty()),"a real dart bought one challenge"):
			var dir := (m.wizard(0).f.torso.global_position-f.torso.global_position).slide(UP).normalized()
			var yaw := w.face_yaw
			var inward := _step(w,-dir)
			var side := _step(w,dir.cross(UP)*0.63)
			t.check(dir.dot(inward)>0.99 and _step(w,Vector3.ZERO).is_zero_approx(),"retreat becomes approach, rest stays still")
			t.check(is_equal_approx(side.length(),0.63) and absf(side.angle_to(dir)-deg_to_rad(Tuning.f("combo.frenzy.cone_deg")))<0.002,"limited strafe keeps the chosen speed")
			t.check(w.face_yaw==yaw and not RuneTrap.takes(f).has("draw") and not f.has_meta(&"ord_red_veil"),"no aim reversal or colour filter")
			pairs_of(m).touch("light","bolt",f.head.global_position)
			t.check(_step(w,-dir).dot(dir)<-0.99 and not RuneTrap.claim_control(f,0.1),"Light clears the limit and immunity is retained")
	await Kit.close(self,m)


func test_first_followup_wound_breaks_the_frenzy_and_the_jet_never_renews_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.64,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var pen: Caster = m.casters[0]
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		var ex := Grammar.extras(c.spec)
		var debt := pen.pool.blood_debt_total
		var mana := pen.pool.mana
		var k := float(ex.beam_blood_per_s)/maxf(0.00001,float(ex.beam_mana_per_s))
		if t.check(await until(HZ,func():return notes.has("frenzy")),"first jet linked"):
			var deadline: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(await until(HZ,func():return notes.has("broken") and hits.size()>=2),"another actual cut frees the mind")
			await Kit.steps(self,9)
			t.check(not f.has_meta(&"ord_frenzy") and RuneTrap._cc_until[f.get_instance_id()]==deadline,"one control and one immunity claim")
			t.check(pen.pool.mana<mana and pen.pool.blood_debt_total>debt,"both prices continue")
			t.check(absf(pen.pool.blood_debt_total-debt-(mana-pen.pool.mana)*k)<0.008,"one proportional split on each tick")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_eyes_averted_or_crowned_keep_freedom_to_move_after_the_dart() -> void:
	for crown: bool in [false,true]:
		var m := await duel()
		await lane(m,5.91,5.0)
		var f := m.wizard(1).f
		_watch(m,m.wizard(0).f.torso.global_position,crown)
		if crown:
			f.set_meta(&"ord_clear_mind",true)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			t.check(await until(HZ,func():return not hits.is_empty()),"the physical cut still lands")
			t.check(not f.has_meta(&"ord_frenzy") and RuneTrap.claim_control(f,0.1),"no control or immunity was used")
		if crown:
			f.remove_meta(&"ord_clear_mind")
		await Kit.close(self,m)


func test_dodge_is_still_a_choice_and_only_its_direction_is_limited() -> void:
	var m := await duel()
	await lane(m,5.97,5.0)
	var w := m.wizard(1)
	var f := w.f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return f.has_meta(&"ord_frenzy")),"live challenge"):
		var d := DuelDodge.of(w)
		var dir := (m.wizard(0).f.torso.global_position-f.torso.global_position).slide(UP).normalized()
		if t.check(is_instance_valid(d) and d.can_dash(),"dash available"):
			var stock := d.charges
			t.check(d.dodge(-dir) and d.charges==stock-1 and d.dash_dir.dot(dir)>0.99,"the same charge buys an inward dodge")
			c.retire()
			t.check(not f.has_meta(&"ord_frenzy"),"interrupt releases the runner")
	await Kit.close(self,m)


func test_story_sound_and_psychic_draws_pay_different_premiums() -> void:
	for tag: String in ["frenzy","heart_drum"]:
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
