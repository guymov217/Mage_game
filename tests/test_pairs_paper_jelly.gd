extends "res://tests/dark_floor_kit.gd"
const ID := "paper_jelly"
const ORDER := "levitation+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func _moving(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			t.check(notes.has("pressure") and hits.size()>=1 and hits.size()<=4,"bounded contacts on this moving body")
	await Kit.close(self,m)


func test_a_confirmed_arm_sting_and_a_real_snip() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.21,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("floated")),"a paid thread found real tissue"):
			var p: VoxelPart = notes.floated
			var side := m.wizard(1).wand_side()
			var other := "L" if side=="R" else "R"
			t.check(hits.size()==2 and hits[1].part==p and p.part_name=="forearm"+side,"the sting was on the actual wand arm")
			var bell: Node3D = c.bells[0]
			await Kit.steps(self,HZ/5)
			if t.check(is_instance_valid(bell),"a live physical bell"):
				var d := Vector3.LEFT
				var raised: Vector3 = c.tilt(f,d,side)
				t.check(raised.y>0.0 and d.is_equal_approx(c.tilt(f,d,other)),"only the stung side drifts high")
				t.check(c.tilt(f,(d-UP*0.31).normalized(),side).y<0.0,"deliberately aiming low still works")
				var at := bell.global_position.lerp(p.global_position,0.5)
				c.blade(at-Vector3.RIGHT*0.24,at+Vector3.RIGHT*0.24,0.03)
				t.check(notes.has("snipped") and not f.has_meta(&"ord_jelly_thread") and d.is_equal_approx(c.tilt(f,d,side)),"a blade breaks the actual thread")
	await Kit.close(self,m)


func test_rune_touches_a_shin_and_psychic_restores_the_brace() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.64,5.0)
	var f := m.wizard(1).f
	var spot := f.torso.global_position
	spot.y = 0.0
	f.teleport(spot+Vector3.FORWARD*3.6,true)
	var c := await cast_pair(m,BOOK[ID],"rune",spot)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not notes.has("bell"),"the doorway waits")
		f.teleport(spot,true)
		if t.check(await until(2*HZ,func():return notes.has("floated")),"a stepper is stung"):
			t.check(c.unsteady(f) and String(notes.floated.part_name).begins_with("shin"),"only a stung boot loses its brace")
			pairs_of(m).touch("psychic","bolt",c.bells[0].global_position)
			t.check(c.bells.is_empty() and not c.unsteady(f),"psychic restores footing")
	await Kit.close(self,m)


func test_drop_a_sailing_orb_before_it_hatches() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.62,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.gates.is_empty(),"orb in flight"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("gravity","bolt",c.gates[0].at)
		await Kit.steps(self,HZ)
		t.check(notes.has("dropped") and not notes.has("bell") and not notes.has("pressure"),"no hunter remains after the counter")
	await Kit.close(self,m)


func test_story_sting_tracks_a_real_target() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var count: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("sting")),"thread in the moving room"):
			t.check(notes.sting.fighter==a and a.visual.cell_count()<count,"original creature lost cells")
	await shut(d)


func test_cutting_a_sting_before_the_hit_callback_revokes_its_receipt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.21,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("sting")),"the thread reached flesh"):
			if t.check(not c.bells.is_empty(),"the original bell"):
				var bell: Node3D = c.bells[0]
				c.felt("blades",bell.global_position,0.22,0.93,f.torso.global_position)
				t.check(c.wounds.is_empty() and c.stings.is_empty() and not f.has_meta(&"ord_jelly_thread"),"cut revokes even a pending receipt")
				await Kit.steps(self,HZ/3)
				t.check(not f.has_meta(&"ord_jelly_thread"),"the later damage callback cannot strand the arm")
	await Kit.close(self,m)
