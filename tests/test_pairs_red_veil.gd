extends "res://tests/dark_floor_kit.gd"
const ID := "red_veil"
const ORDER := "blood+light"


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
	# Let a second, paid shot find the coat. Both hands are still under
	# player input so no bot can raise a Ward or move beyond the return.
	var m := await lab_match(BOOK[ID], {"pairs_both_seats":true,"foe":"still"})
	await lane(m,2.14,5.0)
	var own := m.wizard(0).f
	var foe := m.wizard(1).f
	# Use the first physical stroke on its authored ticks. Never retry the hook.
	aim_at(m,foe.torso.global_position)
	var hand: CasterInput = m.inputs[0]
	var path := pair_stroke(m,BOOK[ID],"imbue",0.16)
	var cursor: int = m.casters[0].events.size()
	await draw_wall_grid([hand],[path])
	var paid := _grid_receipt(hand,path,BOOK[ID],first_hand,cursor,"imbue")
	var hook: CastEvent = m.casters[0].last_event
	await Kit.steps(self,3)
	var c: Node = pairs_of(m).last
	if t.check(paid and hook.blood_debt>0.0 and hook.mana_before==hook.mana_after and is_instance_valid(c) and c.ev==hook and c.coat>0.0,"seat one paid the original Red Veil Imbue") and windy_paid(c,ID,"imbue"):
		print("VEIL_HOOK ",own.slot," ",hook.spec.form," debt ",hook.blood_debt)
		var notes: Dictionary = c.told
		var applied := []
		var contacts := []
		var source_id := c.get_instance_id()
		var attacker := foe.get_instance_id()
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
			if h.get_meta(&"pair","")!=ORDER or h.momentum()<=0.0:
				return
			if f==own and h.caster_id==foe.slot:
				contacts.append("incoming")
			elif f==foe and h.caster_id==own.slot and h.get_meta(&"red_eye",0)==source_id:
				contacts.append("return")
			t.check(part.fighter==f and h.point.is_finite() and h.school=="blood" and h.kind=="cut","contact on the actual struck body"))
		# At this range a projectile can land and retire before the last
		# pen-up frame. Use the new paid event from this seat as the receipt.
		var before: CastEvent = m.casters[1].last_event
		var start: int = m.casters[1].events.size()
		await rival_casts(m,BOOK[ID])
		var shot: CastEvent = m.casters[1].last_event
		print("VEIL_BOLT ",m.casters[1].events.size()-start," ",shot.spec.form if shot!=null and shot.spec!=null else "none"," ",contacts)
		if t.check(shot!=null and shot!=before and shot!=hook and shot.stroke!=null and shot.spec!=null
				and shot.caster==m.casters[1].wizard and m.casters[1].events.size()==start+1
				and shot.blood_debt>0.0 and shot.mana_after==shot.mana_before and shot.spec.form=="bolt"
				and shot.spec.subject+"+"+shot.spec.payload==ORDER,"paid Red Veil Bolt from seat two"):
			var reached := await until(HZ,func():return notes.get("returned",-1)==attacker)
			await Kit.steps(self,12)
			print("VEIL_REPLY ",contacts," ",notes.keys()," ",applied)
			t.check(reached and notes.has("shed") and notes.get("pressure")==attacker and notes.get("sender")==foe and applied==[attacker],"one return to the original shooter")
			t.check(contacts==["incoming","return"],"the incoming Bolt and one physical counter landed in order")
	await Kit.close(self,m)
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


func windy_paid(c: Node,id: String,form: String) -> bool:
	return t.check(_story_receipt(c,id,form),id+" costs only the real Blood payment")


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func test_red_flash_costs_health_preserves_control_and_fades() -> void:
	var m := await duel()
	await lane(m,5.81,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var ci: CasterInput = m.inputs[1]
	var hand := ci.wand_hand()
	var hits := gravity_hits(m,f,ORDER)
	var pen: Caster = m.casters[0]
	var before := pen.pool.blood_debt_total
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("red") and not hits.is_empty()),"the contact was seen"):
			t.check(hits.size()==1 and hits[0].h.wet>0.0 and is_equal_approx(pen.pool.blood_debt_total-before,c.ev.blood_debt),"one wet dart and one payment")
			t.check(f.has_meta(&"ord_red_veil") and not f.has_meta(&"ord_red_eye") and not pairs_of(m).blinded(f) and RuneTrap.claim_control(f,0.1),"no blind, control or one-sided shutter")
			ci.begin(hand)
			var a := ci.pen
			var d := Vector2(18,5)
			ci.look(d)
			t.check(ci.drawing and (ci.pen-a).is_equal_approx(d),"same stroke and free draw")
			ci.cancel()
			t.check(await until(HZ*3,func():return not f.has_meta(&"ord_red_veil")),"colour returned")
	await Kit.close(self,m)


func test_averted_face_escapes_the_veil_but_not_the_actual_dart() -> void:
	var m := await duel()
	await lane(m,5.78,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,false)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("glint") and not hits.is_empty()),"body cut and light contact")
		t.check(not notes.has("red") and not f.has_meta(&"ord_red_veil"),"looking away was enough")
	await Kit.close(self,m)


func test_shadow_on_the_eye_restores_colour_but_not_the_price() -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("red")),"red veil"):
			pairs_of(m).touch("shadow","bolt",f.head.global_position)
			t.check(notes.has("clear") and not f.has_meta(&"ord_red_veil") and c.ev.blood_debt>0.0,"shadow clears the filter")
	await Kit.close(self,m)


func test_held_contact_renews_the_filter_and_retirement_removes_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	_watch(m,m.wizard(0).f.torso.global_position,true)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("red")),"the jet flashed"):
			var q: Dictionary = c.veils[f.get_instance_id()]
			var expiry := float(q.end)
			t.check(await until(HZ,func():return q.end>expiry),"held contact renewed the same filter")
			m.court.caster.unpress(m.court.caster.wand_hand())
			c.retire()
			t.check(not f.has_meta(&"ord_red_veil"),"no abandoned filter")
	await Kit.close(self,m)


func test_a_new_teammate_keeps_free_movement_and_colour() -> void:
	for tag: String in ["red_veil","frenzy","swoon"]:
		var m := await duel()
		await lane(m,5.87,5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		_watch(m,me.torso.global_position,true)
		if tag=="swoon":
			f.arm["R"].fore.bleed = 1.37
			f.arm["L"].fore.bleed = 1.49
		var c := await cast_pair(m,BOOK[tag],"bolt",f.torso.global_position)
		var key := &"ord_red_veil" if tag=="red_veil" else (&"ord_frenzy" if tag=="frenzy" else &"ord_swoon")
		if windy_paid(c,tag,"bolt") and t.check(await until(HZ,func():return f.has_meta(key)),tag+" enemy contact"):
			var notes: Dictionary = c.told
			var retreat := (f.torso.global_position-me.torso.global_position).slide(UP).normalized()
			if tag=="swoon":
				t.check(RuneTrap.takes(f).has("draw") and RuneTrap.reaction(f).has("kneel"),"faint and recovery pose started")
			if tag=="frenzy":
				t.check(c.approach(f,retreat).dot(retreat)<-0.7,"control really redirected retreat")
			for body: Fighter in [me,f]:
				body.set_meta(&"duel_players",4)
				body.set_meta(&"duel_side",0)
			t.check(SpellHits.teammate(me.slot,f),"actual allied relationship")
			if tag=="frenzy":
				t.check(c.approach(f,retreat).is_equal_approx(retreat),"released before the next input tick")
			await Kit.steps(self,2)
			t.check(not f.has_meta(key) and notes.has("clear" if tag=="red_veil" else ("released" if tag=="frenzy" else "awake")),tag+" returned immediately")
			if tag=="swoon":
				t.check(not RuneTrap.takes(f).has("draw") and not RuneTrap.reaction(f).has("kneel"),"both gates were released")
		await Kit.close(self,m)
