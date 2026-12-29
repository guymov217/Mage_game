extends "res://tests/dark_floor_kit.gd"
const ID := "tremor_hand"
const ORDER := "sound+telekinesis"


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


func test_only_the_held_wand_line_changes_and_the_cursor_stays_put() -> void:
	# The lab normally admits paid pair actors from seat zero only.
	# Test the actual rival inside the same Nova radius as the direct sweep.
	var m := await lab_match(BOOK[ID],{"pairs_both_seats":true})
	await lane(m,1.5,2.6)
	var f := m.wizard(0).f
	var ci: CasterInput = m.inputs[0]
	# Nova is an instant release. Check the rival's actual paid event.
	var rival: CasterInput = m.inputs[1]
	m.casters[1].symbols = BOOK[ID].duplicate()
	aim_at(m,f.torso.global_position,1)
	var page := pair_stroke(m,BOOK[ID],"nova",0.23,0,1)
	var cursor: int = m.casters[1].events.size()
	await draw_wall_grid([rival],[page])
	t.check(_grid_receipt(rival,page,BOOK[ID],12,cursor,"nova"),"one paid rival Nova on its own stroke")
	var paid: CastEvent = m.casters[1].last_event
	t.check(paid!=null and paid.slot==1 and paid.caster==m.wizard(1) and paid.has_meta(&"unique_pair"),
		"the rival's paid instant release belongs to the pair actor")
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	t.check(is_instance_valid(c) and c.ev==paid and c.source==m.wizard(1).f,"the rival owns this Nova")
	if windy_paid(c,ID,"nova") and t.check(f.has_meta(&"ord_resounding_grip"),"the paid Nova leased the wand arm"):
		var hand := ci.wand_hand()
		t.check(c.sample_offset(f,1-hand,0.071,900.0)==Vector2.ZERO,"the other hand receives no recognizer offset")
		ci.press(hand)
		if t.check(ci.drawing and ci.stroke!=null,"the affected hand can still draw"):
			ci.tremor_frac = 0.0
			ci.trial_tremor = 0.0
			var here := ci.pen+Vector2(47.0,31.0)
			ci.pen_to(here)
			var delta := ci.stroke.points[-1]-here
			t.check(ci.pen==here and delta.length()>0.001 and delta.length()<=ci.stroke.screen_height()*Tuning.f("combo.shake.amp")+0.01,"only the actual bounded sample moved")
			pairs_of(m).touch("arcane","bolt",c.told.grip.global_position)
			ci.pen_to(here+Vector2(22.0,0.0))
			t.check(not f.has_meta(&"ord_resounding_grip") and ci.stroke.points[-1].is_equal_approx(ci.pen),"the following sample immediately recovers")
			ci.cancel()
	await Kit.close(self,m)


func test_the_leg_mark_expires_and_never_offsets_a_wand() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.43,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f)+Vector3.LEFT*2.71)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"floor trap"):
		var notes: Dictionary = c.told
		f.teleport(c.trap.at,true)
		if t.check(await until(HZ,func():return notes.has("buckled")),"the stepping shin was caught"):
			t.check(notes.buckled in RuneTrap.shins_of(f) and f.has_meta(&"ord_buckled_shin") and not f.has_meta(&"ord_resounding_grip"),"the restriction follows the actual leg")
			t.check(c.sample_offset(f,0,0.05,900.0)==Vector2.ZERO,"no hand penalty from a leg hit")
			await Kit.steps(self,ceili(Tuning.f("combo.shake.s")*HZ)+7)
			t.check(not f.has_meta(&"ord_buckled_shin"),"sprint is released on timeout")
	await Kit.close(self,m)


func test_a_gust_stops_the_travelling_front_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.fronts.is_empty(),"a travelling sound wave"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.fronts[0].at)
		await Kit.steps(self,HZ)
		t.check(notes.has("scattered") and hits.is_empty() and not notes.has("grip"),"no hidden grip survives the dispersal")
	await Kit.close(self,m)


func test_a_held_note_does_not_renew_the_same_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.38,5.0)
	var f := m.wizard(1).f
	var ci: CasterInput = m.inputs[0]
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam") and t.check(await until(HZ/2,func():return not c.grips.is_empty()),"the first note caught an arm"):
		var q: Dictionary = c.grips[f.get_instance_id()]
		var first: float = q.until
		await Kit.steps(self,ceili(float(c.cfg.pulse_s)*HZ)+3)
		t.check(c.controlled.size()==1 and float(q.until)==first and not hits.is_empty(),"a later note has no second control window")
		ci.unpress(ci.wand_hand())
		await Kit.steps(self,4)
		t.check(not f.has_meta(&"ord_resounding_grip"),"letting go releases the arm")
	else:
		ci.unpress(ci.wand_hand())
	await Kit.close(self,m)
