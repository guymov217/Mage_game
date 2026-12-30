extends "res://tests/clutter_kit.gd"
const ID := "clockwork_swing"
const ORDER := "time+animation"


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
	await _moving(ID,ORDER)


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


func test_clockwork_has_real_wood_a_real_slot_and_second_physical_contact() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("wound") and hits.size()==1),"Time wound and real stock"):
			var q: Dictionary = c.seats[0]
			var b: Breakable.Piece = q.b
			var centre: Vector3 = q.at
			t.check(_slots(m,0)==1 and b.freeze and b.has_meta(&"ord_woken_prop"),"a dedicated slot and one physical body")
			t.check(await until(HZ,func():return hits.size()>=2),"moving seat contacted a limb")
			if hits.size()>=2:
				t.check(hits[1].h.school=="animation" and absf(hits[1].h.velocity.normalized().dot(q.side))>0.97,"a sideways swat")
			t.check(await until(HZ*2,func():return notes.has("fell")),"the clock released the seat")
			t.check(q.at==centre and _slots(m,0)==0 and int(notes.get("ticks",0))>=3,"fixed hinge with several beats")
			t.check(is_instance_valid(b) and b.is_in_group(&"ammo") and not b.has_meta(&"ord_woken_prop") and b.collision_layer==Breakable.LAYER_RUBBLE,"that same seat fell as real rubble")
	await Kit.close(self,m)


func test_bare_yard_keeps_time_contact_but_cannot_create_a_free_seat() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("bare") and hits.size()==1 and f.has_meta(&"hour_grip")),"the slow and dent survive empty stock")
		await Kit.steps(self,HZ*2)
		t.check(not notes.has("ticks") and hits.size()==1 and _slots(m,0)==0,"no invented furniture")
	await Kit.close(self,m)


func test_full_summon_roster_leaves_the_wood_in_place() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var wood := _bench(m,foot_of(f)+Vector3.FORWARD*1.08)
	for i: int in Tuning.i("duel.max_summons"):
		var reserved := Node.new()
		reserved.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(reserved)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("full") and notes.has("pressure")),"no bypass of the summon cap")
		t.check(not notes.has("wound") and not wood.broken and wood.collision_layer!=0,"the object is available for another spell")
	await Kit.close(self,m)


func test_necromancy_and_chaos_cancel_different_parts_of_the_same_swing() -> void:
	for school: String in ["necromancy","chaos"]:
		var m := await duel()
		await lane(m,6.08,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("wound")),"a real armed seat"):
				var b: Breakable.Piece = c.seats[0].b
				pairs_of(m).touch(school,"blunt",b.global_position if school=="necromancy" else c.seats[0].at)
				t.eq(f.has_meta(&"hour_grip"),school=="necromancy","Necromancy leaves the slow, Chaos pops the pocket")
				t.check(_slots(m,0)==0 and notes.has("seized" if school=="necromancy" else "fell"),"no unowned swing")
				await Kit.steps(self,HZ*2)
				t.check(hits.size()==1 and not notes.has("swats"),"only the Time wound")
		await Kit.close(self,m)
