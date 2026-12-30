extends "res://tests/root_floor_kit.gd"
const ID := "nerve_tic"
const ORDER := "lightning+psychic"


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


func _armed(m: DuelMatch) -> Node:
	var ci: CasterInput = m.inputs[1]
	var f := m.wizard(1).f
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(m.casters[0].charge!=null,"the first bolt is paid and ready"):
		return null
	m.casters[1].symbols = ["M"]
	aim_at(m,m.wizard(0).f.torso.global_position,1)
	var s := stroke("M","bolt",0.23,0.0)
	ci.press(ci.wand_hand())
	var i := 1
	var fr := 0
	while true:
		fr += 1
		while i<s.size() and s.times[i]<=float(fr)/HZ:
			ci.look(s.points[i]-s.points[i-1])
			i += 1
		await frames(1)
		if float(fr)/HZ>=maxf(s.released_at,s.times[-1]) and i>=s.size():
			break
	ci.unpress(ci.wand_hand())
	await frames(1)
	if not t.check(ci.charged() and m.casters[0].charge!=null,"both charged separately through their own pens"):
		return null
	aim_at(m,f.torso.global_position)
	await tap(m.court,m.court.caster.wand_hand())
	await Kit.steps(self,1)
	return pairs_of(m).last


func _release(on_beat: bool) -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("beat")),"warning resolves into a real beat"):
			if not on_beat:
				await Kit.steps(self,ceili(float(c.cfg.window_s)*HZ)+2)
			if t.check(m.casters[1].charge!=null,"drawing and aiming survive the beat"):
				var evt: CastEvent = m.casters[1].charge.ev
				var point := m.wizard(0).f.torso.global_position
				var want := m.wizard(1).tip().direction_to(point)
				t.check(m.casters[1].fire({"point":point}),"ordinary paid release")
				t.check(evt.spec.subject=="fire" and evt.spec.form=="bolt","no forced glyph or ending change")
				t.check(evt.has_meta(&"ord_tic")==on_beat,"a release between beats holds true")
				var error := rad_to_deg(want.angle_to(evt.aim_dir))
				t.check((error>0.5 and error<4.0) if on_beat else error<0.1,"the physical angle is bounded and timed")
		c.retire()
		t.check(not f.has_meta(&"ord_tic"),"the hand is free again")
	await Kit.close(self,m)


func test_a_release_on_the_beat_moves_without_changing_the_spell() -> void:
	await _release(true)


func test_there_is_a_safe_window_between_beats() -> void:
	await _release(false)


func _clear(kind: String) -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(f.has_meta(&"ord_tic"),"paid arc tags a wrist"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.rhythms[f.get_instance_id()]
		c.felt(kind,q.p.global_position,0.54,1.0,c.ev.tip)
		t.check(not f.has_meta(&"ord_tic") and notes.has("stilled"),"the counter releases the hand")
		await Kit.steps(self,HZ)
		t.check(not notes.has("beat"),"no late twitch")
	await Kit.close(self,m)


func test_light_settles_the_wrist() -> void:
	await _clear("light")


func test_earth_grounds_the_beat() -> void:
	await _clear("earth")


func test_many_beats_cost_one_hit() -> void:
	var m := await duel()
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ*3)
		t.check(int(notes.get("beat",0))>=2 and hits.size()==1 and not f.has_meta(&"ord_tic"),"beats share a single wound and release")
	await Kit.close(self,m)


func test_a_familiar_follows_its_current_summoners_side() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var me: Fighter = c.source
		var saved := a.memory.duplicate()
		me.set_meta(&"duel_side",0)
		me.set_meta(&"duel_players",4)
		var ally := 1 if me.slot==0 else 0
		t.check(SpellHits.teammate(ally,me),"fixture uses the real team referee")
		a.memory["summoner"] = ally
		t.check(not c.eligible(a),"an allied wizard's familiar remains protected")
		a.memory["summoner"] = me.slot
		t.check(not c.eligible(a),"my own familiar remains protected")
		a.memory["summoner"] = 3
		t.check(c.eligible(a),"the same target is available to an enemy")
		me.remove_meta(&"duel_side")
		me.remove_meta(&"duel_players")
		if saved.has("summoner"):
			a.memory["summoner"] = saved.summoner
		else:
			a.memory.erase("summoner")
	await shut(d)
