extends "res://tests/root_floor_kit.gd"
const Native := preload("res://scripts/duel/school_bolt.gd")
const ID := "overhead_slam"
const ORDER := "arcane+space"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	var m := await duel()
	await lane(m,5.56,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"charged Bolt in an ordinary duel"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"real motion before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(2*HZ,func():return not hits.is_empty()),"the moving rival met the release")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and notes.has("pressure"),"a single paid injury")
	await Kit.close(self,m)


func test_lab_bolt_uses_the_original_paid_fold_once() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.07,5.0)
	var lab: Native = m.court.get_node("PartyMagic").lab
	var pairs: Node = pairs_of(m)
	var before: int = pairs.serial
	var serial := lab.serial
	var f := m.wizard(1).f
	var cast := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var ev: CastEvent = m.casters[0].last_event
	if t.check(ev!=null and Native.Fold.matches(ev) and Native.Wire.paid(m,ev),"paid clean first-seat Lab Bolt"):
		t.eq(ev.spec.subject+"+"+ev.spec.payload,ORDER,"the exact paid order arrived")
		t.check(cast==null and not ev.has_meta(&"unique_pair") and pairs.serial==before,"no parallel pair actor")
		var mana: float = m.casters[0].pool.mana
		var fold := lab.fold
		if t.check(fold!=null and fold.stage=="warning" and ev.get_meta(&"fold_cast",-1)==serial+1,"the original warning owns this event"):
			t.eq(fold.down,ID=="overhead_slam","native vertical or side exit")
			t.check(not pairs.launch(ev) and lab.launch(ev),"a replay is acknowledged only by the original owner")
			t.check(lab.fold==fold and lab.serial==serial+1 and pairs.serial==before,"one serial after replay")
			t.eq(m.casters[0].pool.mana,mana,"repeated dispatch costs nothing")
			var state: Dictionary = fold.last
			if t.check(await until(HZ*2,func():return state.result!=""),"the original swept body resolved"):
				t.eq(state.result,"drop" if ID=="overhead_slam" else "blast","the native impact reached the rival")
				t.eq(state.claims,1,"one motion claim")
	await Kit.close(self,m)


func _drop_trial(case_: String) -> void:
	var m := await duel()
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("exit")),"the physical entry opened a fixed mouth"):
			var exit: Vector3 = notes.exit
			t.check(hits.is_empty() and notes.has("swallowed") and not notes.has("paid_off"),"the approach caused no injury")
			if case_=="ward":
				m.cams[1].pitch = deg_to_rad(66.0)
				m.inputs[1].press(1-m.inputs[1].wand_hand())
			elif case_=="step":
				f.teleport(foot_of(f)+Vector3.LEFT*2.09,true)
			elif case_=="arcane":
				c.arcane(exit,0.38)
			elif case_=="space":
				c.felt("space",exit,0.38,1.0,exit)
			if case_=="fall":
				if t.check(await until(HZ,func():return not hits.is_empty()),"the warned sphere hit the crown"):
					var h: HitEvent = hits[0].h
					t.check(h.velocity.y<0.0 and h.velocity.slide(Vector3.UP).is_zero_approx() and h.get_meta(&"exit_point")==exit,"vertical wound from the fixed exit")
					t.check(notes.down.y<0.0 and notes.down.slide(Vector3.UP).is_zero_approx(),"vertical impulse without shove across the floor")
					await Kit.steps(self,HZ/2)
					t.check(hits.size()==1 and not Knockback.own_push.has(h.get_instance_id()),"no second impulse owner survives")
			else:
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not notes.has("paid_off"),"the real counter stopped the fall")
				if case_=="ward":
					t.check(notes.has("overhead"),"an upward Ward intercepted the descending force")
					m.inputs[1].unpress(1-m.inputs[1].wand_hand())
				elif case_!="step":
					t.check(notes.has("sealed"),"the marked door actually closed")
	await Kit.close(self,m)


func test_downward_only_from_the_aperture() -> void:
	await _drop_trial("fall")


func test_step_away_after_the_orb_disappears() -> void:
	await _drop_trial("step")


func test_raise_ward_after_beating_the_first_sweep() -> void:
	await _drop_trial("ward")


func test_opposing_space_swallows_the_mouth() -> void:
	await _drop_trial("space")


func test_arcane_hits_the_ceiling_gate() -> void:
	await _drop_trial("arcane")
