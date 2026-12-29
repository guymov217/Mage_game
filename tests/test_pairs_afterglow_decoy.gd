extends "res://tests/glass_rule_kit.gd"
const ID := "afterglow_decoy"
const ORDER := "light+illusion"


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
	await moving_lens(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_lens(ID,ORDER)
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


func test_a_needle_hits_once_and_the_public_lure_stays_at_launch() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.copies.size()==1,"one glowing decoy"):
		var q: Dictionary = c.copies[0]
		var old: Vector3 = c.origin
		t.check(q.at==old and q.image._caster==owner and q.image.mask==1,"the public copy belongs to the shooter")
		t.check(await until(HZ,func():return not hits.is_empty()) and hits.size()==1 and is_equal_approx(hits[0].h.heat,0.2),"one real scorched pit")
		owner.teleport(foot_of(owner)+Vector3.BACK*1.37,true)
		await Kit.steps(self,5)
		var guide := preload("res://scripts/duel/pairs/shadow_twin.gd")
		var eye := f.torso.global_position
		var real := owner.torso.global_position
		t.check(q.image.global_position==old and guide.offer(f,owner,eye,real,0)==old and real.distance_to(old)>0.72,"the seeker takes the abandoned return line")
		pairs_of(m).touch("light","flash",old)
		t.check(c.copies.size()==1 and owner.has_meta(&"ord_shadow_echo"),"ordinary Light cannot erase a light double")
		pairs_of(m).touch("shadow","pulse",old)
		t.check(c.copies.is_empty() and c.faded.is_empty() and not owner.has_meta(&"ord_shadow_echo"),"Shadow restores the body and its actual aim point")
	await Kit.close(self,m)


func test_a_physical_stone_clears_the_copy_but_continues_flying() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.copies.size()==1,"launch image"):
		var marks: Dictionary = c.told
		var at: Vector3 = c.copies[0].at
		owner.teleport(foot_of(owner)+Vector3.BACK*2.15,true)
		await Kit.steps(self,6)
		var p := SpellPhysics.bolt({"cast":837110,"school":"earth","from":at+Vector3.RIGHT*1.21,"to":at-Vector3.RIGHT*2.0,"caster":f,"size":1,"charge":0.74,"draw":false,"speed":25.0,"J":5.2})
		if t.check(p!=null and await until(HZ/3,func():return marks.has("hit_copy")),"a swept body breaks the decoy"):
			t.check(await until(HZ/5,func():return p.pos.x<at.x-0.27) and p.outcome!="blocked","the decoy never becomes cover")
	await Kit.close(self,m)


func test_a_rune_shows_the_caster_at_the_chosen_spot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at+Vector3.BACK*4.31,true)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty() and c.copies.size()==1,"one visible trap"):
		t.check(c.copies[0].at.distance_to(c.trap.at+UP*0.94)<0.02 and c.struck.is_empty(),"the decoy waits above the real rune")
		c.retire()
		t.check(c not in m.court.solid.blade_walls and c.copies.is_empty() and c.faded.is_empty(),"retirement removes sweep and tint")
	await Kit.close(self,m)


func test_burst_leaves_three_traces_with_one_body_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.83,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		t.check(await until(HZ,func():return c.copies.size()==3),"a trail of three figures")
		t.check(hits.size()==1 and hits[0].h.momentum()<=c.budget+0.001,"three rays share the body cap")
	await Kit.close(self,m)
