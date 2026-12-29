extends "res://tests/dark_floor_kit.gd"
const ID := "late_arc"
const ORDER := "illusion+lightning"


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


func test_three_probes_are_silent_before_the_real_entry_burn() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.59,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(notes.get("feints")==3 and c.due.size()==1 and hits.is_empty(),"three visuals precede one real ticket")
		if t.check(await until(HZ,func():return c.feints.is_empty()),"last visible feint arrived"):
			t.check(hits.is_empty() and c.struck.is_empty() and c.blocked.is_empty(),"no early power or Ward debit")
		if t.check(await until(HZ,func():return not hits.is_empty()),"the paid arc arrived"):
			t.check(hits.size()==1 and hits[0].h.charge_e>0.0 and hits[0].part==notes.entry and notes.entry.fighter==f,"one charged burn on the chosen body")
			t.check(notes.get("limp")==f.get_instance_id(),"the real contact alone may claim a limp")
	await Kit.close(self,m)


func test_the_real_arc_bends_through_a_side_pool() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.83,5.0)
	var f := m.wizard(1).f
	var p := foot_of(m.wizard(0).f).lerp(foot_of(f),0.57)+Vector3.BACK*0.97
	var pool: Dictionary = pairs_of(m).water_floor.lay(p,0.47,3.47)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("detour") and not hits.is_empty()),"the real arc arrived by water"):
			t.check((notes.detour as Vector3).distance_to(pool.at)<0.15 and absf(hits[0].h.velocity.z)>0.25,"the lateral approach is in the real impulse")
			t.check(hits.size()==1 and hits[0].part.fighter==f,"no charge on a phantom body")
	await Kit.close(self,m)


func test_light_leaves_a_pending_real_arc_for_earth_to_stop() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.due.is_empty(),"a delayed real discharge"):
		var q: Dictionary = c.due[0]
		var at: Vector3 = q.a.lerp(q.b,0.55)
		pairs_of(m).touch("light","bolt",at)
		t.check(c.exposed and c.feints.is_empty() and c.due.size()==1,"Light removed only the early arrivals")
		pairs_of(m).touch("earth","bolt",at)
		t.check(c.told.has("grounded") and c.due.is_empty(),"Earth took the actual arc")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"no deferred hit escaped")
	await Kit.close(self,m)


func test_existing_control_denies_a_limp_but_keeps_the_real_burn() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.76,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,1.42),"another active control")
		t.check(await until(HZ,func():return hits.size()==1),"the physical arc still arrived")
		t.check(not notes.has("limp") and notes.get("pressure")==f.get_instance_id(),"the extra control was refused")
	await Kit.close(self,m)
