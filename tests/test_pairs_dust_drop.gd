extends "res://tests/dark_floor_kit.gd"
const ID := "dust_drop"
const ORDER := "gravity+illusion"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_paid_drop_warning() -> void:
	await gravity_warning(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"bolt","a horizontal guard leaves the sky open")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"burst","a close guard still leaves the ceiling open")
	await Kit.close(self,m)


func test_one_footprint_in_a_field_of_discs() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one scheduled drop"):
		var marks: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		if t.check(q.echoes.size()==2,"an actual warning and two bluffs"):
			var fake: Vector3 = q.echoes[0]
			t.check(fake.distance_to(q.at)>float(q.r) and fake.distance_to(q.at)<=3.0*float(q.r),"a safe phantom lies in reach")
			f.teleport(fake,true)
			await Kit.steps(self,HZ)
			t.check(marks.has("landed") and hits.is_empty() and not marks.has("pressure"),"a phantom does not land a hit")
	await Kit.close(self,m)


func test_light_strips_the_disguise_without_resetting_time() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.33,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"a real warning"):
		var q: Dictionary = c.marks[0]
		var marks: Dictionary = c.told
		var scheduled: float = q.due
		if t.check(not q.echoes.is_empty(),"a visible decoy"):
			var p: Vector3 = q.echoes[0]+UP*0.19
			c.lit_segment(p-UP*0.16,p+UP,0.067,m.wizard(1).f)
			t.check(q.echoes.is_empty() and marks.has("revealed") and q.due==scheduled,"light exposed the original drop")
			t.check(await until(HZ,func():return not hits.is_empty()) and marks.get("pressure")==f.get_instance_id(),"the real weight still lands")
	await Kit.close(self,m)


func test_burst_is_two_real_drops_but_one_hit_per_victim() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.58,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst") and t.check(c.marks.size()==2,"only two paid footprints"):
		var cap: float = c.budget
		t.check(c.marks.all(func(q):return q.echoes.size()==2),"each fall has its own decoys")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and hits[0].h.momentum()<=cap+0.001,"overlapping weights share one payment")
	await Kit.close(self,m)


func test_rune_cannot_be_triggered_by_crossing_the_copy() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",f.torso.global_position)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty() and not c.trap.echoes.is_empty(),"a disguised floor trap"):
		var real: Vector3 = c.trap.at
		var fake: Vector3 = c.trap.echoes[0]
		f.teleport(fake,true)
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not marks.has("sprung") and not marks.has("marker"),"the decoy can be crossed freely")
		f.teleport(real,true)
		t.check(await until(HZ,func():return marks.has("sprung") and marks.has("marker")),"only the original arms the fall")
	await Kit.close(self,m)


func test_light_can_find_a_high_phantom_before_it_falls() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.65,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one paid fall"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		if t.check(not q.echoes.is_empty(),"a false mass above the initial warning"):
			var sky: Vector3 = q.echoes[0]+UP*float(c.cfg.drop_m)
			c.lit_segment(sky-Vector3.RIGHT,sky+Vector3.RIGHT,0.14,m.wizard(1).f)
			t.check(notes.has("revealed") and q.echoes.is_empty() and not q.lifted,"the beam struck the high image away from the floor")
			t.check(await until(HZ,func():return notes.has("pressure")),"the untargeted real fall still lands")
	await Kit.close(self,m)
