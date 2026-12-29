extends "res://tests/measure_kit.gd"


func glass_rule_bot(pair: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction gap")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "actual delayed snapshot"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			foe.facing = atan2(-axis.x,-axis.z)
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			foe.pos = me.pos + axis * 8.6
			t.eq(offer.call(), "bolt", "do not offer short cones at distance")
			if pair == "psychic+size":
				foe.facing = atan2(axis.x,axis.z)
				t.eq(offer.call(),"","a turned back never gives a direct gaze")
				foe.facing = atan2(-axis.x,-axis.z)
			foe.ward = true
			t.eq(offer.call(), "", "do not spend a paid shot into the pane")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "beam", "a near still target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "rune" if pair == "shadow+size" else "wall", "catch his next footfall")
			foe.airborne = true
			t.eq(offer.call(), "", "he is off the floor")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.16
			t.eq(offer.call(), "burst", "commit to the near answer")
			foe.ward = true
			t.eq(offer.call(), "", "even at short range stop at a ward")
	await Kit.close(self,m)


func moving_lens(id: String, order: String) -> void:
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
			t.check(notes.has("pressure") and hits.size()==1,"one hit on this moving body")
	await Kit.close(self,m)


func friendly_lens(id: String, order: String) -> void:
	var m := await duel()
	await lane(m, 5.83, 5.0)
	var f := m.wizard(1).f
	for body: Fighter in [f, m.wizard(0).f]:
		body.set_meta(&"duel_side", 0)
		body.set_meta(&"duel_players", 4)
	var hits := gravity_hits(m, f, order)
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if windy_paid(c, id, "bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(hits.is_empty() and not notes.has("pressure") and not f.has_meta(&"ord_nib_owner") and not f.has_meta(&"ord_range_lens") and not f.has_meta(&"measure_owner"), "an allied bypass has no wound, lens, weight or resized rod")
	await Kit.close(self, m)


func charcoal_greave(id: String, whole: bool) -> void:
	for swap: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.7, 5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(["greaves"])
		var foot := foot_of(f)
		f.teleport(foot + Vector3.FORWARD * 4.4, true)
		var w := _watch_sweep(pairs_of(m), m.casters[0], f, id, "rune")
		var c := await cast_pair(m, BOOK[id], "rune", foot)
		if not t.check(not w.is_empty(), id + " tracked in DIRECT_SWEEP") or not _paid_sweep(w, m.casters[0], c, id) or not windy_paid(c, id, "rune"):
			await Kit.close(self, m)
			return
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(is_instance_valid(c) and c.struck.is_empty() and not c.trap.is_empty(), "the armed trap waits for a step")
		f.teleport(foot, true)
		if not t.check(await until(HZ, func(): return is_instance_valid(c) and not c.stamps.is_empty() and w.landed), "physical contact before settling"):
			await Kit.close(self, m)
			continue
		var s: Dictionary = c.stamps[0]
		var p: VoxelPart = s.p
		if not t.check(p in RuneTrap.shins_of(f) and not s.cell.is_empty() and s.cell.ad.id == "greaves" and w.affected and w.struck.has(w.target), "real strike on a specific covered shin"):
			await Kit.close(self, m)
			continue
		var plate: Dictionary = s.cell.ad
		var mass := p.mass
		if swap:
			f.set_armor_pieces([])
			f.set_armor_pieces(["greaves"])
		await Kit.steps(self, 11)
		if swap:
			var fresh: Array = (p.get_meta(&"armor", []) as Array).filter(func(a): return a.id == "greaves")
			t.check(fresh.size() == 1 and not is_same(plate, fresh[0]) and not fresh[0].has("forge_owner") and not fresh[0].has("charcoal_cells"), "the replacement is clean")
			t.check(notes.get("changed_plate") == p and not notes.has("charred") and not p.has_meta(&"ord_charcoal"), "no stale coat or bare mark after a swap")
		elif t.check(is_instance_valid(c) and c.coals.size() == 1, "the original stayed on"):
			var q: Dictionary = c.coals[0]
			t.check(q.p == p and not q.gear.is_empty() and is_same(q.gear.ad, plate) and plate.get("forge_owner") == c.get_instance_id(), "the paid hand owns this exact plate")
			t.check(not q.cells.is_empty() and q.whole == whole and (q.cells.size() == int(plate.alive)) == whole and p.mass < mass, "one brittle patch or the whole surviving plate")
			c.retire()
			t.check(not p.has_meta(&"ord_charcoal") and is_equal_approx(p.mass, mass), "released just the missing mass")
		t.check(not plate.has("forge_owner") and not plate.has("charcoal_cells"), "no stranded cell claims")
		await Kit.close(self, m)
