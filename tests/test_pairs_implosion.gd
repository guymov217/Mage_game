extends "res://tests/root_floor_kit.gd"
const Native := preload("res://scripts/duel/school_bolt.gd")
const ID := "implosion"
const ORDER := "space+arcane"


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
	await terrain_offer(ORDER,"rune")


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


func _burst_trial(case_: String) -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and not notes.has("pull") and hits.is_empty(),"ring alone neither pulls nor injures"):
			var exit: Vector3 = notes.exit
			var start := (f.torso.global_position-exit).slide(Vector3.UP).normalized()
			if case_=="close":
				c.arcane(exit,0.46)
				await Kit.steps(self,HZ)
				t.check(notes.has("sealed") and not notes.has("collapsed") and hits.is_empty(),"preemptive Arcane stops both phases")
			elif t.check(await until(HZ,func():return notes.has("pull")),"first movement drawn toward the ring"):
				t.check(hits.is_empty() and notes.pull.dot(start)<0.0,"the pull alone never pays a body injury")
				if case_=="reverse":
					f.teleport(Vector3(exit.x,foot_of(f).y,exit.z)-start*0.72,true)
				elif case_=="escape":
					f.teleport(foot_of(f)+start*2.52,true)
				elif case_=="seal":
					c.arcane(exit,0.39)
				if case_ in ["seal","escape"]:
					await Kit.steps(self,HZ)
					t.check(hits.is_empty() and not notes.has("push") and notes.has("sealed" if case_=="seal" else "escaped"),"escape or seal denies the second phase")
				elif t.check(await until(HZ,func():return not hits.is_empty()),"the second phase paid one outward hit"):
					var mult := -1.0 if case_=="reverse" else 1.0
					t.check(notes.push.dot(start)*mult>0.0 and hits[0].h.velocity.dot(start)*mult>0.0,"exit side at the actual burst sets the sign")
					t.check(hits[0].h.get_meta(&"exit_point")==exit and absf(notes.pull.length()-notes.push.length()*0.3)<0.001,"one fixed mouth and a bounded draw")
					await Kit.steps(self,HZ/2)
					t.eq(hits.size(),1,"no second injury")
	await Kit.close(self,m)


func test_the_blast_reverses_the_pull() -> void:
	await _burst_trial("normal")


func test_crossing_the_exit_reverses_the_blast() -> void:
	await _burst_trial("reverse")


func test_move_beyond_the_burst_after_intake() -> void:
	await _burst_trial("escape")


func test_close_before_the_chime() -> void:
	await _burst_trial("close")


func test_arcane_can_stop_an_open_intake() -> void:
	await _burst_trial("seal")


func test_collapsing_a_neighbouring_paid_tunnel_closes_both_living_eyes() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var f := m.wizard(1).f
	var owner := m.wizard(0).f
	var prism := await cast_pair(m,BOOK.gaze_tunnel,"bolt",f.torso.global_position)
	if windy_paid(prism,"gaze_tunnel","bolt"):
		var proof: Dictionary = prism.told
		if t.check(await until(HZ,func():return proof.has("connected")),"a real linked tunnel is open"):
			var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
			if windy_paid(c,ID,"bolt"):
				var notes: Dictionary = c.told
				t.check(f.has_meta(&"ord_gaze_tunnel") and owner.has_meta(&"ord_gaze_tunnel") and not notes.has("collapsed"),"the warning has not closed either eye")
				if t.check(await until(HZ,func():return notes.has("collapsed")),"the intake began at the second mouth"):
					t.check(proof.has("disconnected") and not f.has_meta(&"ord_gaze_tunnel") and not owner.has_meta(&"ord_gaze_tunnel"),"both permissions ended on the collapse tick")
	await Kit.close(self,m)
