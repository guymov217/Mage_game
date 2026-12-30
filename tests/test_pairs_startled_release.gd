extends "res://tests/root_floor_kit.gd"
const ID := "startled_release"
const ORDER := "psychic+lightning"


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


func _held(case_: String) -> void:
	var m := await duel()
	await lane(m,3.99,5.0)
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("armed")),"the brow receives a warning") and t.check(m.casters[1].charge!=null,"a paid outgoing bolt is waiting"):
			var h: Caster = m.casters[1]
			var paid: CastEvent = h.charge.ev
			var fire := []
			h.cast.connect(func(e: CastEvent):fire.append(e))
			if case_=="ground":
				c.felt("earth",m.wizard(1).f.head.global_position,0.5,1.0,c.ev.tip)
			elif case_=="early":
				t.check(h.fire(),"the victim can release before the fork closes")
			await Kit.steps(self,ceili(float(c.cfg.warn_s)*HZ)+2)
			if case_=="ground":
				t.check(fire.is_empty() and h.charge!=null and notes.has("insulated"),"the waiting spell is preserved")
			else:
				t.check(fire.size()==1 and fire.front()==paid and not paid.auto_fired,"original paid spell released once")
				t.check(notes.has("misfired")== (case_=="live") and not notes.has("limp"),"an early fire avoids the secondary control")
				t.check(paid.mana_after<paid.mana_before and paid.caster==m.wizard(1),"the bolt retains its payer")
	await Kit.close(self,m)


func test_held_bolt_leaves_in_the_original_hands() -> void:
	await _held("live")


func test_early_release_avoids_the_penalty() -> void:
	await _held("early")


func test_earth_keeps_the_held_charge() -> void:
	await _held("ground")


func test_an_unloaded_wand_takes_a_brief_shock() -> void:
	var m := await duel()
	await lane(m,5.2,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("limp")),"the uncharged body takes a real stumble")
		t.check(hits.size()==1 and f.stagger>0.0 and not notes.has("misfired"),"one physical brow wound only")
	await Kit.close(self,m)


func test_a_light_pulse_removes_a_gathering_fork() -> void:
	var m := await duel()
	await lane(m,5.2,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("armed")),"visible warning"):
			c.felt("light",f.head.global_position,0.52,1.0,c.ev.tip)
			await Kit.steps(self,HZ)
			t.check(notes.has("insulated") and not notes.has("limp"),"clearing light during the warning")
	await Kit.close(self,m)


func test_only_the_owner_of_the_incoming_hit_gets_a_reply() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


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
		t.check(not c._valid_viewer(a),"an allied wizard's familiar remains protected")
		a.memory["summoner"] = me.slot
		t.check(not c._valid_viewer(a),"my own familiar remains protected")
		a.memory["summoner"] = 3
		t.check(c._valid_viewer(a),"the same target is available to an enemy")
		me.remove_meta(&"duel_side")
		me.remove_meta(&"duel_players")
		if saved.has("summoner"):
			a.memory["summoner"] = saved.summoner
		else:
			a.memory.erase("summoner")
	await shut(d)


func test_a_blocked_release_preserves_charge_and_control_immunity() -> void:
	var m := await duel()
	await lane(m,3.99,5.0)
	var f := m.wizard(1).f
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var h: Caster = m.casters[1]
		if t.check(await until(HZ,func():return notes.has("armed")),"a paid incoming warning") and t.check(h.charge!=null,"paid outgoing charge"):
			var paid: CastEvent = h.charge.ev
			var fired := []
			h.cast.connect(func(e: CastEvent):fired.append(e))
			h.input.holds[&"frost_cocoon"] = true
			await Kit.steps(self,ceili(float(c.cfg.warn_s)*HZ)+2)
			h.input.holds.erase(&"frost_cocoon")
			t.check(notes.get("restrained",-1)==f.get_instance_id() and not notes.has("limp"),"the hold suppresses only that warning")
			t.check(fired.is_empty() and h.charge!=null and h.charge.ev==paid,"an attempted release keeps the same ticket")
			t.check(RuneTrap.claim_control(f,0.08),"no control immunity for an effect that did not occur")
			t.check(h.fire() and fired.size()==1 and fired[0]==paid,"the owner fires the original charge once after the hold")
	await Kit.close(self,m)
