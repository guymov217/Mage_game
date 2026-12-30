extends "res://tests/root_floor_kit.gd"
const ID := "afterspot"
const ORDER := "arcane+light"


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
	await moving_aperture(ID,ORDER)


func _eyes(case_: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="turn":
			aim_at(m,f.torso.global_position+Vector3.RIGHT*7.21,1)
			await Kit.steps(self,HZ)
			t.check(notes.has("averted") and not notes.has("afterspot") and hits.size()==1,"averting the eyes keeps the impact but prevents the spot")
		elif t.check(await until(HZ,func():return notes.has("afterspot")),"the viewer faced the lamp"):
			var eye := f.torso.global_position
			var facing := Vector3(sin(m.wizard(1).face_yaw),0.0,cos(m.wizard(1).face_yaw))
			t.check(c.conceals(f,eye+facing*5.7) and not c.conceals(f,eye+facing.rotated(Vector3.UP,0.67)*5.7),"only a central angular patch")
			t.check(not c.conceals(me,eye) and not me.has_meta(&"ord_afterspot") and hits.size()==1,"only the struck observer")
			if case_=="shadow":
				c.shade(f.head.global_position,0.74)
			elif case_=="space":
				c.felt("space",f.head.global_position,0.77,1.0,c.ev.tip)
			elif case_=="retire":
				c.retire()
			else:
				await Kit.steps(self,HZ*2)
			t.check(not f.has_meta(&"ord_afterspot"),"sight restored on every exit")
	await Kit.close(self,m)


func test_the_centre_is_missing_and_the_edges_remain() -> void:
	await _eyes("wait")


func test_turning_avoids_the_spot_not_the_blow() -> void:
	await _eyes("turn")


func test_shadow_damps_the_white_mark() -> void:
	await _eyes("shadow")


func test_space_clears_the_local_mark() -> void:
	await _eyes("space")


func test_retiring_a_light_never_leaves_a_blind_viewer() -> void:
	await _eyes("retire")


func test_imbue_has_one_eligible_aggressor() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func _rune_allies(tag: String) -> void:
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK[tag],"rune",foot)
	if windy_paid(c,tag,"rune") and t.check(not c.trap.is_empty(),tag+" planted a real rune"):
		var notes: Dictionary = c.told
		for body: Fighter in [f,me]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		await Kit.steps(self,HZ/3)
		var waiting: bool = is_instance_valid(c) and not c.trap.is_empty()
		if t.check(waiting and not notes.has("sprung") and c.struck.is_empty(),tag+" waits with no friendly receipt"):
			t.check(not f.in_air() and c.flat_gap(f,c.trap.at)<=float(c.trap.r),tag+" teammate actually inside")
			for body: Fighter in [f,me]:
				body.remove_meta(&"duel_side")
				body.remove_meta(&"duel_players")
			t.check(await until(HZ,func():return notes.get("sprung")==f),tag+" same paid rune elects a hostile entrant")
			t.check(await until(HZ,func():return notes.has("pressure")),tag+" actual hostile contact")
	await Kit.close(self,m)


func _familiar_allies(tag: String,gate: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[tag],"bolt")
	if windy_paid(c,tag,"bolt"):
		var me: Fighter = c.source
		var slots := a.memory.duplicate()
		var can_target := func() -> bool: return not c._ally(a) if gate=="_ally" else bool(c.call(gate,a))
		me.set_meta(&"duel_side",0)
		me.set_meta(&"duel_players",4)
		var ally := 1 if me.slot==0 else 0
		t.check(SpellHits.teammate(ally,me),tag+" team referee")
		a.memory["summoner"] = ally
		t.check(not can_target.call(),tag+" allied summon")
		a.memory["summoner"] = me.slot
		t.check(not can_target.call(),tag+" own summon")
		a.memory["summoner"] = 3
		t.check(can_target.call(),tag+" hostile summon")
		me.remove_meta(&"duel_side")
		me.remove_meta(&"duel_players")
		if slots.has("summoner"):
			a.memory["summoner"] = slots.summoner
		else:
			a.memory.erase("summoner")
	await shut(d)


func test_afterspot_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("afterspot")
	await _familiar_allies("afterspot","_allowed")


func test_pinhole_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("pinhole")
	await _familiar_allies("pinhole","_allowed")


func test_thought_jolt_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("thought_jolt")
	await _familiar_allies("thought_jolt","_allowed")


func test_clear_mind_protects_allied_summons_and_its_first_facing_friend() -> void:
	await _familiar_allies("clear_mind","_ally")
	var m := await duel()
	await lane(m,5.0,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var foot := f.torso.global_position
	foot.y = 0.0
	f.teleport(foot+Vector3(0,0,-4.4),true)
	var c := await cast_pair(m,BOOK["clear_mind"],"rune",foot)
	if windy_paid(c,"clear_mind","rune") and t.check(not c.trap.is_empty(),"one protective eye"):
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,f,"psychic+arcane")
		for body: Fighter in [f,me]:
			body.set_meta(&"duel_side",0)
			body.set_meta(&"duel_players",4)
		await Kit.steps(self,HZ)
		f.teleport(foot,true)
		aim_at(m,me.head.global_position,1)
		t.check(await until(HZ,func():return notes.get("sprung")==f),"the facing ally consumes this eye")
		t.check(hits.is_empty() and notes.get("crown")==f.get_instance_id() and f.get_meta(&"ord_clear_mind",null)==c,"crown belongs to this ally and cast without damage")
	await Kit.close(self,m)


func test_root_cage_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("root_cage")
	await _familiar_allies("root_cage","_allowed")


func test_burrow_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("burrow")
	await _familiar_allies("burrow","valid")
