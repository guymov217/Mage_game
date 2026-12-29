extends "res://tests/dark_floor_kit.gd"
const ID := "second_spring"
const ORDER := "life+time"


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


func test_snipped_vine_repeats_the_lighter_wound_without_a_second_claim() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("gripped")),"real knee knot"):
			var q: Dictionary = c.stumps[0]
			var claim: Dictionary = c.used
			var due: float = q.until
			var budget: float = c.budget
			pairs_of(m).touch("blades","cut",q.a+UP*0.27)
			t.check(notes.has("severed") and q.knot.done,"the victim can walk away now")
			t.check(await until(HZ*2,func():return hits.size()>=2),"an opponent who stayed got the second wound")
			if hits.size()==2:
				t.check(hits[1].h.momentum()<hits[0].h.momentum() and hits[0].h.momentum()+hits[1].h.momentum()<=budget+0.001,"one bounded replay")
			t.check(claim.size()==1 and is_equal_approx(float(q.until),due) and not notes.has("time_slow"),"no slow bubble or renewed control")
	await Kit.close(self,m)


func test_burn_the_stump_or_scramble_the_clock() -> void:
	for how: String in ["fire","chaos"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.17,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("planted")),"fixed stump"):
				pairs_of(m).touch(how,"blunt",notes.planted+UP*0.15)
				await Kit.steps(self,HZ*2)
				t.check(notes.has("charred" if how=="fire" else "scrambled") and not notes.has("sprouted") and hits.size()==1,how+" stopped the second wound")
		await Kit.close(self,m)


func test_a_well_timed_exit_beats_the_replay() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("planted")),"a rooted location"):
			pairs_of(m).touch("blades","cut",notes.planted+UP*0.31)
			f.teleport(foot_of(f)+Vector3.RIGHT*3.23,true)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("sprouted") and not notes.has("replayed") and hits.size()==1,"the plant grew where the enemy used to be")
	await Kit.close(self,m)


func test_the_sap_coat_stitches_two_cuts_but_never_a_third() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.81,5.0)
	var me := m.wizard(0).f
	me.torso.bleed = 3.7
	me.by_name.shinL.bleed = 3.5
	me.by_name.shinR.bleed = 2.9
	var c := await cast_pair(m,BOOK[ID],"imbue",me.torso.global_position,0.17)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		t.check(notes.has("stitch") and not notes.has("second_stitch"),"one immediate stitch")
		t.check(await until(HZ*2,func():return notes.has("second_stitch")),"a second cut closes from the stump")
		t.check(preload("res://scripts/duel/pairs/life_suture.gd").wounds(me).size()==1 and notes.stitch!=notes.second_stitch,"one open wound remains")
	await Kit.close(self,m)


func test_fire_at_the_old_cast_cannot_burn_a_caught_seed() -> void:
	var m := await lab_match(BOOK.catcher,{"foe":"still","pairs_both_seats":true})
	await lane(m,8.0,5.0)
	var me := m.wizard(0).f
	var spot := foot_of(me).lerp(foot_of(m.wizard(1).f),0.23)
	var sentry := await cast_pair(m,BOOK.catcher,"raise",spot)
	if windy_paid(sentry,"catcher","raise") and t.check(not sentry.mitts.is_empty(),"paid shoulder sentry"):
		var state: Dictionary = sentry.told
		var c := await rival_casts(m,BOOK[ID],"bolt")
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a real incoming seed"):
			var p: SolidPieces.Piece = c.thrown[0]
			var first := p.id
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return p.has_meta(&"catcher_hold")),"the seed is held by the sentry"):
				pairs_of(m).touch("fire","burn",p.pos)
				t.check(p.in_flight() and p.has_meta(&"catcher_hold") and not notes.has("charred"),"no remote burn after transfer")
				c.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"),"former owner cannot retire a caught body")
				t.check(await until(HZ,func():return state.get("sent_back",-1)==first),"same seed returned")
				t.check(p.caster==me and not notes.has("planted"),"no stale planting")
	await Kit.close(self,m)
