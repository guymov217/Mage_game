extends "res://tests/dark_floor_kit.gd"
const ID := "growth_rings"
const ORDER := "nature+time"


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


func test_one_shin_hit_loose_then_tight_then_locked_and_expired() -> void:
	var m := await duel()
	await lane(m,6.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("loose")),"a live root hit the shins"):
			var id := f.get_instance_id()
			var knot: Node = c.coils[id].knot
			var deadline: float = RuneTrap._cc_until[id]
			t.check(float(knot.look.slow)>0.74 and not f.has_meta(&"hour_grip"),"the first loop leaves room to walk")
			t.check(await until(HZ,func():return notes.has("tight")) and knot.look.slow<0.5,"the first growth ring narrows the slack")
			t.check(await until(HZ,func():return notes.has("locked")) and knot.look.slow==0.0,"a late lock on the same grip")
			t.check(RuneTrap._cc_until[id]==deadline and hits.size()==1 and not notes.has("replayed"),"one physical wound and one original immunity window")
			await Kit.steps(self,HZ)
			t.check(not is_instance_valid(knot) or knot.done,"the hold expires")
	await Kit.close(self,m)


func test_stepping_out_of_the_first_loose_loop_is_final() -> void:
	var m := await duel()
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("loose")),"a live loose snare"):
			var a := foot_of(f)
			f.teleport(a+Vector3.RIGHT*1.17,true)
			await Kit.steps(self,4)
			f.teleport(a,true)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("escaped") and not notes.has("tight") and not notes.has("locked"),"returning to the same footprint never renews the hold")
	await Kit.close(self,m)


func test_fire_a_blade_or_chaos_free_the_same_paid_grip() -> void:
	for school: String in ["fire","blades","chaos"]:
		var m := await duel()
		await lane(m,6.17,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("loose")),"the racing line landed"):
				var q: Dictionary = c.coils[f.get_instance_id()]
				pairs_of(m).touch(school,"cut" if school=="blades" else "blunt",q.at+UP*0.27)
				t.check(q.knot.done and c.coils.is_empty(),"a physical grip was released by "+school)
				await Kit.steps(self,HZ*2)
				t.check(not notes.has("locked") and not notes.has("sprouted"),"the cut cannot regrow like Second Spring")
		await Kit.close(self,m)


func test_a_blade_interrupts_the_root_before_it_reaches_the_enemy() -> void:
	var m := await duel()
	await lane(m,10.23,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/4,func():return not c.races.is_empty() and c.races[0].road.size()>=4),"real runner above the floor"):
			pairs_of(m).touch("blades","cut",c.races[0].road[2]+UP*0.062)
			await Kit.steps(self,HZ)
			t.check(notes.has("cut") and hits.is_empty() and not notes.has("loose"),"no delayed grip after the line was cut")
	await Kit.close(self,m)
