extends "res://tests/root_floor_kit.gd"
const ID := "iron_mind"
const ORDER := "psychic+metal"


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


func _trial(case_: String) -> void:
	var m := await duel()
	await lane(m,4.18,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	me.set_armor_pieces(["lorica"] if case_!="plain" else [])
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("magnetic")),"the brow owns the change"):
			var h: Caster = m.casters[1]
			if case_ in ["light","lightning"]:
				c.felt(case_,f.head.global_position,0.44,1.0,c.ev.tip)
				t.check(not f.has_meta(&"ord_iron_mind") and notes.has("cleared"),"the correct counter frees the marked wand")
			if t.check(h.charge!=null,"existing shot has not fired by itself"):
				var ev: CastEvent = h.charge.ev
				var aim := me.torso.global_position+Vector3.FORWARD*0.79
				var d := h.wizard.tip().direction_to(aim)
				t.check(h.fire({"point":aim}),"paid shot launched normally")
				await Kit.steps(self,HZ/2)
				t.check(ev.aim_dir.dot(d)>0.999,"the initial direction is unchanged")
				t.check(notes.has("bent")== (case_=="plate"),"curves require a visible conductor and a live mark")
			if is_instance_valid(c):
				c.retire()
			t.check(not f.has_meta(&"ord_iron_mind"),"retirement frees the owner")
	await Kit.close(self,m)


func test_the_opponents_real_shot_curves_after_release() -> void:
	await _trial("plate")


func test_an_open_lane_has_no_magnet() -> void:
	await _trial("plain")


func test_light_clears_the_brow() -> void:
	await _trial("light")


func test_lightning_demagnetises_the_wand() -> void:
	await _trial("lightning")


func test_only_the_marked_owner_waits_for_a_shot() -> void:
	var m := await duel()
	await lane(m,5.13,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("magnetic")),"marked gaze"):
			var q: Dictionary = c.minds[f.get_instance_id()]
			t.check(q.f==f and not m.wizard(0).f.has_meta(&"ord_iron_mind"),"mark belongs only to the actual viewer")
			await Kit.steps(self,4*HZ)
			t.check(not f.has_meta(&"ord_iron_mind"),"duration expires even if no shot arrives")
	await Kit.close(self,m)


func test_the_coat_replies_to_the_original_attacker() -> void:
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


func test_the_mark_turns_a_real_outgoing_body_with_a_single_angular_budget() -> void:
	var m := await duel()
	await lane(m,4.18,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	me.set_armor_pieces(["lorica"])
	var c := await _armed(m)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var h: Caster = m.casters[1]
		if t.check(await until(HZ,func():return notes.has("magnetic")),"a real mark") and t.check(h.charge!=null,"real charged Bolt"):
			var paid: CastEvent = h.charge.ev
			var q: Dictionary = c.minds[f.get_instance_id()]
			var cap := deg_to_rad(float(c.cfg.turn_deg))
			var actual: SolidPieces.Piece
			t.check(h.fire({"point":me.torso.global_position+Vector3.FORWARD*0.79}),"the marked wizard releases")
			for frame: int in HZ/2:
				for p: SolidPieces.Piece in m.court.solid.live():
					if p.caster==f and p.school=="fire" and p.state==SolidPieces.FLY and q.seen.has("p%d"%p.id):
						actual = p
						break
				if actual!=null:
					break
				await Kit.steps(self,1)
			if t.check(actual!=null,"the bent body belongs to the payer and is still in flight"):
				var key := "p%d"%actual.id
				var used := float(q.seen[key])
				t.check(used>0.0 and paid.caster==h.wizard and paid.mana_after<paid.mana_before,"the physical shot consumes a real paid release")
				await Kit.steps(self,HZ/2)
				t.check(float(q.seen[key])>=used and float(q.seen[key])<=cap+0.0001,"every step shares this missile's angular cap")
	await Kit.close(self,m)
