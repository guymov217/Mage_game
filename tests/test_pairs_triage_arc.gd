extends "res://tests/root_floor_kit.gd"
const ID := "triage_arc"
const ORDER := "lightning+life"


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
	await moving_aperture(ID,ORDER)


func _same(m: DuelMatch) -> void:
	for body: Fighter in [m.wizard(1).f,m.wizard(0).f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)


func _jump(case_: String) -> void:
	var m := await duel()
	var close := case_=="loop"
	await lane(m,3.19 if close else 6.22,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	if case_=="aid":
		_same(m)
	var hits := gravity_hits(m,f,ORDER)
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if t.check(m.court.caster.charged(),"a paid arc before the cut"):
		var patient := me if case_ in ["loop","far"] else f
		if case_ not in ["blade","fire"]:
			patient.torso.bleed = 3.9
			patient.head.bleed = 0.81
		aim_at(m,f.torso.global_position)
		await tap(m.court,m.court.caster.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if case_ in ["blade","fire"]:
				if t.check(await until(HZ,func():return notes.has("stitched")),"the struck foe gains one physical knot"):
					var tie: Node = c.tied.front()
					var a: Vector3 = tie.anchor+Vector3.UP*0.19
					if case_=="blade":
						c.blade(a-Vector3.RIGHT,a+Vector3.RIGHT,0.17)
					else:
						c.flame(a,0.18)
					t.check(tie.done and notes.has("severed" if case_=="blade" else "burnt"),"the same visible knot comes off")
			else:
				await Kit.steps(self,HZ/4)
				if case_=="aid":
					t.check(notes.has("mended") and hits.is_empty(),"a teammate never takes the lightning burn")
				elif case_=="seek":
					t.check(notes.get("sought",0)==f.get_instance_id() and hits.size()==1,"the dry injured enemy is a valid target")
					t.check(not notes.has("mended"),"no hostile healing")
				else:
					t.check(hits.size()==1 and notes.has("looped")==close,"only an in-range caster receives the return")
				if case_ in ["loop","aid"]:
					t.check(patient.torso.bleed==0.0 and patient.head.bleed>0.0,"exactly the worst live cut closes")
				elif case_=="far":
					t.check(patient.torso.bleed>0.0,"the return never exceeds the real chain range")
	await Kit.close(self,m)


func test_seek_a_dry_cut() -> void:
	await _jump("seek")


func test_mend_only_the_worst_wound() -> void:
	await _jump("aid")


func test_only_a_nearby_caster_can_receive_the_return() -> void:
	await _jump("loop")


func test_no_long_range_self_heal() -> void:
	await _jump("far")


func test_cut_the_live_knot() -> void:
	await _jump("blade")


func test_burn_the_live_knot() -> void:
	await _jump("fire")


func test_healthy_crossing_leaves_a_real_rune_for_a_later_patient() -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[ID],"rune",foot)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),ID+" paid live rune"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,ORDER)
		_same(m)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),ID+" no healthy receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),ID+" teammate inside")
			f.torso.bleed = 3.9
			t.check(await until(HZ,func():return notes.get("mended")==f.get_instance_id()),"a new wound draws the spark")
			t.check(f.torso.bleed==0.0,"the cut closed")
			t.check(notes.get("sprung")==f and hits.is_empty(),ID+" same patient and no injury")
	await Kit.close(self,m)
