extends "res://tests/soil_draw_kit.gd"
const ID := "running_lot"
const ORDER := "chaos+nature"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await soil_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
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
		t.eq(offer.call(),"rune","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	soil_seed(m,ORDER,"nature")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ*2,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	soil_audit(ORDER)


func test_rolled_bramble_is_not_a_standalone_book_entry_and_respects_the_cap() -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	soil_seed(m,ORDER,"nature")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(not Pairs.table().has("nature+nature") and not c.road.is_empty(),"a roll-only address with a real warning")
		if t.check(await until(HZ*2,func():return notes.has("bed") and not hits.is_empty()),"the paid thorn bed reached the floor"):
			soil_paid(c,ORDER)
			var child: Node = c.actor
			t.check(child.spec.subject=="nature" and child.spec.payload=="nature" and c.roll_ids==["nature+nature"],"one rolled double")
			t.check(child.spec.power<=minf(2.25,c.spec.power*Tuning.f("chaos.power"))+0.001,"no multiplied double bonus")
			var at: Vector3 = child.mats.front().at
			child.flame(at+UP*0.14,1.71)
			t.check(child.mats.is_empty() and notes.has("burnt"),"fire breaks the active patch")
	await Kit.close(self,m)


func test_walking_across_the_actual_bed_suffers_one_brief_grip() -> void:
	var m := await duel()
	await lane(m,5.69,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	soil_seed(m,ORDER,"nature")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("bed")),"real mat"):
			var pt: Vector3 = notes.bed
			f.teleport(pt,true)
			await Kit.steps(self,HZ/4)
			f.teleport(pt+Vector3.FORWARD*0.63,true)
			t.check(await until(HZ,func():return notes.has("step") and hits.size()>=2),"a real moving tread received a shallow cut")
			t.check(notes.has("hooked") and hits.back().h.kind=="cut" and not hits.back().h.can_sever,"one catch with no severance")
	await Kit.close(self,m)


func test_a_raised_target_can_get_clear_before_the_settle() -> void:
	var m := await duel()
	await lane(m,7.73,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	soil_seed(m,ORDER,"nature")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		# Clear the leading edge just before settlement. A target who
		# jumped at the wand flash can already be back on the floor.
		if not t.check(await until(HZ,func():return notes.has("floor_runner") or notes.has("bed")),"the bramble was released"):
			await Kit.close(self,m)
			return
		t.check(not notes.has("bed") and hits.is_empty(),"clear the floor before it opens")
		_arc_stance(f,foot_of(f)+UP*2.75)
		if t.check(await until(HZ,func():return notes.has("bed")),"the body still paid its floor patch"):
			t.check(f.torso.global_position.y>2.0 and hits.is_empty() and not notes.has("thorn"),"a high opponent escaped the ground impact")
	await Kit.close(self,m)


func test_time_rewinds_a_moving_floor_body_before_it_can_spring() -> void:
	var m := await duel()
	await lane(m,9.06,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	soil_seed(m,ORDER,"earth")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,8)
		var a: Vector3 = c.road[-1]
		pairs_of(m).touch("time","bolt",a)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and not notes.has("floor_runner") and hits.is_empty(),"no later impact after Time")
	await Kit.close(self,m)


func test_fire_at_one_tip_consumes_the_connected_ring_only() -> void:
	var m := await duel()
	await lane(m,6.33,5.0)
	soil_seed(m,ORDER,"nature","nova")
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(is_instance_valid(c.actor) and c.actor.mats.size()>=6,"one actual rolled carpet"):
		var child: Node = c.actor
		var a: Vector3 = child.mats.front().at
		t.check(child.mats.any(func(block):return a.distance_to(block.at)>2.5),"the far side lies outside the small flame")
		child.flame(a+UP*0.04,0.13)
		t.check(child.mats.is_empty() and c.told.has("burnt"),"one flash through physically connected thorns")
	await Kit.close(self,m)
