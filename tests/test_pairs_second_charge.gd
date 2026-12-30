extends "res://tests/clutter_kit.gd"
const ID := "second_charge"
const ORDER := "animation+time"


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


func test_one_reassembly_from_the_exact_impact_even_after_the_owner_turns() -> void:
	var m := await duel()
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("scattered") and hits.size()==1),"wood met the intended target"):
			var parts: Array = c.pile.parts
			var from: Vector3 = notes.scattered
			var axis: Vector3 = notes.axis
			t.eq(parts.size(),6,"physical fragments")
			aim_at(m,f.torso.global_position+Vector3.BACK*4.87)
			await Kit.steps(self,HZ/3)
			t.check(parts[0].global_position.distance_to(from)>0.17 and not notes.has("reassembled"),"actual rubble scattered before rewinding")
			if t.check(await until(HZ,func():return notes.has("second") and hits.size()==2),"straight replay through the original lane"):
				t.check(notes.reassembled==from and notes.heading==axis and notes.second==f.get_instance_id(),"no recast, steering or changed start")
				t.check(hits[1].h.momentum()+hits[0].h.momentum()<=cap+0.01 and hits[1].h.school=="animation","real second wound in the same budget")
				await Kit.steps(self,HZ*2)
				t.check(notes.launches==1 and hits.size()==2 and not is_instance_valid(parts[0]),"exactly one replay and no leftover rubble")
	await Kit.close(self,m)


func test_a_sidestep_after_the_first_dent_beats_the_straight_second_charge() -> void:
	var m := await duel()
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("scattered")),"a real impact"):
			f.teleport(foot_of(f)+Vector3.FORWARD*2.61,true)
			aim_at(m,f.torso.global_position)
			await Kit.steps(self,HZ*2)
			t.check(notes.has("reassembled") and notes.axis==notes.heading and hits.size()==1 and not notes.has("second"),"a launched miss, with neither homing nor remote replay")
	await Kit.close(self,m)


func test_an_empty_lane_supplies_neither_the_original_item_nor_its_replay() -> void:
	var m := await duel()
	await lane(m,6.48,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(notes.has("no_prop") and hits.is_empty() and not notes.has("charges") and not notes.has("reassembled"),"no counterfeit prop")
	await Kit.close(self,m)


func test_chaos_interrupts_the_rewind_and_necromancy_takes_the_material() -> void:
	for school: String in ["chaos","necromancy"]:
		var m := await duel()
		await lane(m,6.49,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("scattered")),"a real material debt"):
				var parts: Array = c.pile.parts
				pairs_of(m).touch(school,"blunt",notes.scattered)
				t.check(notes.has("scrambled" if school=="chaos" else "seized"),"the correct counter")
				await Kit.steps(self,HZ*2)
				t.check(hits.size()==1 and not is_instance_valid(parts[0]) and not notes.has("reassembled"),"no replay from missing pieces")
		await Kit.close(self,m)


func test_rewind_needs_all_the_original_fragments_and_never_steals_a_claimed_piece() -> void:
	for claimed: bool in [true,false]:
		var m := await duel()
		await lane(m,6.48,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("scattered") and hits.size()==1),"real furniture scattered"):
				var parts: Array = c.pile.parts
				var b: Breakable.Piece = parts[0]
				t.check(b.get_meta(&"ord_woken_prop")==c,"the projectile owns the fragment at launch")
				if claimed:
					b.set_meta(&"ord_woken_prop",m.court)
				else:
					b.queue_free()
				t.check(await until(HZ*2,func():return notes.has("blocked_replay")),"a missing fragment stops reassembly")
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("reassembled"),"no phantom replay")
				t.check(not is_instance_valid(parts[1]),"the old spell discarded its own loose fragments")
				if claimed:
					t.check(is_instance_valid(b) and not b.freeze and b.get_meta(&"ord_woken_prop")==m.court,"the new owner's fragment remained free to move")
		await Kit.close(self,m)


func test_bot_requires_stock_only_for_animation_first() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var bolt := func(order: String) -> bool:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==order and row.form=="bolt":
					return true
			return false
		await _no_chairs(m,me.pos)
		t.check(not bolt.call(ORDER) and bolt.call("time+animation"),"only the initial slow is independent of stock")
		_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.16)
		await Kit.steps(self,3)
		t.check(bolt.call(ORDER),"a real visible bench makes the echo available")
	await Kit.close(self,m)
