extends "res://tests/root_floor_kit.gd"
const ID := "ringing_gaze"
const ORDER := "psychic+sound"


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


func _watch(case_: String) -> float:
	var m := await duel()
	await lane(m,7.45,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var span := 0.0
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("listening")),"the first brow contact records a stare"):
			match case_:
				"air","light": c.felt(case_,f.head.global_position,0.58,1.0,c.ev.tip)
				"avert": aim_at(m,f.torso.global_position+Vector3.RIGHT*8.4,1)
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and hits.front().part==f.head,"one real brow injury")
			if case_ in ["air","light"]:
				t.check(notes.has("quieted") and not notes.has("ring"),"the tell can be damped before it resolves")
			else:
				span = float(notes.get("ring",0.0))
				t.check(span>0.0 and span<=0.59,"bounded response")
	await Kit.close(self,m)
	return span


func test_an_unbroken_stare_costs_more_than_a_glance() -> void:
	var stare := await _watch("held")
	var glance := await _watch("avert")
	t.check(stare>glance+0.08 and glance>0.0,"same spell, same range, different body response")


func test_air_damps_the_ring() -> void:
	await _watch("air")


func test_light_ends_the_gaze() -> void:
	await _watch("light")


func test_a_back_turned_before_arrival_takes_no_brow_hit() -> void:
	var m := await duel()
	await lane(m,8.18,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*8.4,1)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("ring"),"the ripple cannot catch a back")
	await Kit.close(self,m)


func test_a_holding_beam_only_chimes_once_per_viewer() -> void:
	var m := await duel()
	await lane(m,4.89,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("ring"),"keeping eye contact never reapplies damage")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_the_coat_listens_to_the_aggressor() -> void:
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


func _familiar_allies(tag: String,viewer: bool) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[tag],"bolt")
	if windy_paid(c,tag,"bolt"):
		var me: Fighter = c.source
		var slots := a.memory.duplicate()
		var can_target := func() -> bool: return c._valid_viewer(a) if viewer else c.eligible(a)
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


func test_ringing_gaze_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("ringing_gaze")
	await _familiar_allies("ringing_gaze",true)


func test_wrong_foot_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("wrong_foot")
	await _familiar_allies("wrong_foot",false)


func test_sky_mirror_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("sky_mirror")
	await _familiar_allies("sky_mirror",false)


func test_gaze_lift_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("gaze_lift")
	await _familiar_allies("gaze_lift",true)


func test_hanging_drum_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("hanging_drum")
	await _familiar_allies("hanging_drum",false)


func test_standing_wave_waits_for_a_hostile_crossing_and_summoner() -> void:
	await _rune_allies("standing_wave")
	await _familiar_allies("standing_wave",false)


func test_nerve_tic_filters_the_foot_before_recording_the_trigger() -> void:
	await _rune_allies("nerve_tic")
