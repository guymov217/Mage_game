extends "res://tests/wheel_draw_kit.gd"
const ID := "orb_wheel"
const ORDER := "levitation+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await wheel_ward(ID,ORDER)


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
		t.eq(offer.call(),"wall","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	wheel_seed(m,ORDER,"space")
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
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	wheel_audit(ORDER)


func _parked(m: DuelMatch) -> Node:
	var target := m.wizard(1).f.torso.global_position
	var ci := m.court.caster
	aim_at(m,target)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int)->Stroke:return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(ci.charged(),"a real wheel at the wand"):
		return null
	aim_at(m,target)
	ci.press(ci.wand_hand())
	await Kit.steps(self,HZ/4)
	ci.unpress(ci.wand_hand())
	await Kit.steps(self,3)
	return pairs_of(m).last


func test_the_colour_remains_open_until_the_real_rival_crosses() -> void:
	var m := await duel()
	await lane(m,9.43,5.0)
	wheel_seed(m,ORDER,"arcane")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _parked(m)
	if windy_paid(c,ID,"bolt") and t.check(not c.gates.is_empty(),"opened hand parked a live wheel"):
		var q: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		var receipt: Dictionary = c.spec.get_meta(Wheel.TICKET,{})
		t.check(q.mode=="park" and q.face=="arcane" and receipt.tickets.is_empty() and not notes.has("rolled"),"the first face is visible and uncommitted")
		if t.check(await until(HZ*2,func():return notes.has("cycled")),"the parked wheel really changes"):
			t.check(q.face=="space" and hits.is_empty(),"the exposed colour changed before contact")
			m.wizard(0).f.teleport(notes.sender+Vector3.FORWARD*2.17,true)
			f.teleport(c.ground(q.at),true)
			t.check(await until(HZ,func():return notes.has("carried")),"the revealed gate moved the entrant")
			t.check(notes.rolled=="levitation+space" and notes.settled_gate==q.id and hits.size()==1,"one shared wheel and a real movement contact")
	await Kit.close(self,m)


func test_time_holds_one_visible_mine_and_gravity_still_drops_it() -> void:
	var m := await duel()
	await lane(m,9.02,5.0)
	wheel_seed(m,ORDER,"space")
	var c := await _parked(m)
	if windy_paid(c,ID,"bolt") and t.check(not c.gates.is_empty(),"a real parked wheel"):
		var q: Dictionary = c.gates[0]
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",q.at)
		await Kit.steps(self,HZ+HZ/5)
		t.check(q.fixed and q.face=="space" and not notes.has("cycled"),"the counter locks one colour")
		pairs_of(m).touch("gravity","bolt",q.at)
		await Kit.steps(self,HZ)
		t.check(q.mode=="fall" and not notes.has("rolled"),"a dropped mine cannot settle")
	await Kit.close(self,m)


func test_arcane_magnifies_the_actual_running_direction_without_a_second_control() -> void:
	var m := await duel()
	await lane(m,6.76,5.0)
	wheel_seed(m,ORDER,"arcane")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and not c.gates.is_empty() and c.gates[0].at.distance_to(f.torso.global_position)<1.97),"the visible orb is approaching"):
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
					p.apply_central_impulse(f.torso.global_position.direction_to(c.ev.tip).slide(UP).normalized()*3.71*p.mass)
			if t.check(await until(HZ,func():return notes.has("boosted")),"runner accelerated"):
				t.check(notes.rolled=="levitation+arcane" and notes.borrowed.dot(notes.impulse)>0.0 and not notes.has("carried"),"own movement wins instead of a return")
	await Kit.close(self,m)


func test_gravity_drops_the_actual_flying_mine() -> void:
	var m := await duel()
	await lane(m,7.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.gates[0]
		pairs_of(m).touch("gravity","blunt",q.at)
		await Kit.steps(self,HZ*2)
		t.check(notes.get("dropped")==q.id and q.mode=="fall" and hits.is_empty() and not notes.has("carried"),"no entry after the orb drops")
	await Kit.close(self,m)


func test_a_rooted_runner_can_spend_the_visible_face_without_taking_a_second_control() -> void:
	var m := await duel()
	await lane(m,6.76,5.0)
	wheel_seed(m,ORDER,"arcane")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and not c.gates.is_empty() and c.gates[0].at.distance_to(f.torso.global_position)<1.97),"visible mine approaching"):
			var root := RuneTrap.new()
			root._set_status(f,"rooted",1.6)
			for p: VoxelPart in f.parts:
				if is_instance_valid(p) and not p.freeze and not p.severed and not p.missing:
					p.apply_central_impulse(f.torso.global_position.direction_to(c.ev.tip).slide(UP).normalized()*3.71*p.mass)
			if t.check(await until(HZ,func():return hits.size()>0),"real contact"):
				t.check(RuneTrap.has_status(f,"rooted") and notes.get("rolled")=="levitation+arcane" and not notes.has("boosted") and not notes.has("carried"),"a blocked ride cannot become a teleport")
			root._end_status(f,"rooted")
			root.free()
	await Kit.close(self,m)
