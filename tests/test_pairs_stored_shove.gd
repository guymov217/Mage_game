extends "res://tests/dark_floor_kit.gd"
const ID := "stored_shove"
const ORDER := "metal+time"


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


func test_a_real_dent_and_lodged_weight_precede_one_delayed_whump() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.81,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pin") and hits.size()==1),"a real slug earned a physical receipt"):
			var tether: Dictionary = c.changes[notes.pin]
			var q: Dictionary = c.pending[f.get_instance_id()]
			t.check(tether.piece.state==SolidPieces.LODGED and tether.p==hits[0].part and hits[0].h.get_meta(&"stored_shove",false),"attached weight belongs to the wounded limb")
			aim_at(m,f.torso.global_position+Vector3.FORWARD*5.0)
			await Kit.steps(self,HZ/3)
			t.check(not notes.has("paid_off") and not notes.has("time_slow"),"no immediate movement effect and no slowing bubble")
			if t.check(await until(HZ,func():return notes.has("whump")),"the delayed impulse landed"):
				t.check(notes.whump==q.dir and notes.speed>0.0 and hits.size()==1,"the original direction survived, no second wound")
				t.check(c.pending.is_empty() and c.paid.size()==1,"only one discharge")
	await Kit.close(self,m)


func test_lightning_drops_the_iron_and_cancels_the_outstanding_impulse() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.81,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("pin")),"an earned lodged slug"):
			var q: Dictionary = c.changes[notes.pin]
			var kg := Knockback.body_mass(f)
			pairs_of(m).touch("lightning","bolt",q.at)
			t.check(q.piece.state!=SolidPieces.LODGED and Knockback.body_mass(f)<kg and notes.has("dislodged"),"the real extra weight fell off")
			await Kit.steps(self,HZ*2)
			t.check(not notes.has("whump"),"no invisible shove")
	await Kit.close(self,m)


func test_chaos_breaks_the_clock_but_leaves_the_paid_wound() -> void:
	var m := await duel()
	await lane(m,6.09,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("stored") and hits.size()==1),"the floor slug arrived"):
			pairs_of(m).touch("chaos","blunt",hits[0].part.global_position)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("scrambled") and hits.size()==1 and not notes.has("paid_off"),"Chaos never undoes the dent or adds a shove")
	await Kit.close(self,m)


func test_a_held_beam_never_restarts_its_clock_and_cannot_pay_more_than_once() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/2,func():return notes.has("stored")),"a real held stream"):
			var q: Dictionary = c.pending[f.get_instance_id()]
			var expiry: float = q.due
			await Kit.steps(self,HZ/4)
			t.check(q.due==expiry and q.dv<=Tuning.f("combo.max_push") and c.pending.size()==1,"one immutable clock, one capped impulse")
			t.check(await until(HZ,func():return notes.has("whump")),"the push did not wait for a beam release")
			m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_a_catcher_keeps_the_real_weight_without_inheriting_the_pending_shove() -> void:
	var m := await lab_match(BOOK.catcher,{"foe":"still","pairs_both_seats":true})
	await lane(m,8.0,5.0)
	var me := m.wizard(0).f
	var spot := foot_of(me).lerp(foot_of(m.wizard(1).f),0.23)
	var sentry := await cast_pair(m,BOOK.catcher,"raise",spot)
	if windy_paid(sentry,"catcher","raise") and t.check(not sentry.mitts.is_empty(),"paid shoulder sentry"):
		var state: Dictionary = sentry.told
		var c := await rival_casts(m,BOOK[ID],"bolt")
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"one actual metal weight"):
			var p: SolidPieces.Piece = c.thrown[0]
			var first := p.id
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return p.has_meta(&"catcher_hold")),"a physical interception"):
				c.retire()
				t.check(p.in_flight() and p.has_meta(&"catcher_hold"),"the retired clock did not destroy the shot")
				t.check(await until(HZ,func():return state.get("sent_back",-1)==first),"the same weight is thrown back")
				t.check(p.caster==me and not notes.has("stored") and not notes.has("whump"),"a returned weight has no pending shove")
	await Kit.close(self,m)
