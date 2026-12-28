extends "res://tests/edge_blood_kit.gd"


func force_edge_bot(order: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "pair decisions ready"):
		m.bot.set_physics_process(false)
		var flat := order == "blades+arcane"
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "burst", "wall", "bolt", "beam"]):
				if row.pair == order:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "one edge at long range")
		foe.ward = true
		t.eq(offer.call(), "", "do not spend into a Ward")
		foe.ward = false
		foe.drawing = false
		foe.vel = Vector3.RIGHT * 5.21
		t.eq(offer.call(), "", "far foe sprinting across the line")
		foe.pos = me.pos + Vector3.LEFT * 4.96
		foe.vel = Vector3.RIGHT * 5.21 if flat else Vector3.ZERO
		t.eq(offer.call(), "wall" if flat else "beam", "intercept the runner or follow a stationary fastening")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		foe.vel = Vector3.RIGHT * 5.21
		t.eq(offer.call(), "nova" if flat else "burst", "answer close pressure")
	await Kit.close(self, m)


func equipped_edge(m: DuelMatch, names: Array) -> Fighter:
	await lane(m, 5.5, 5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(names)
	await Kit.steps(self, 7)
	return f


func cross_wall(m: DuelMatch, f: Fighter, id: String, counter := "") -> Node:
	var point := foot_of(f) - Vector3(1.54, 0.0, 0.0)
	var c := await cast_pair(m, BOOK[id], "wall", point)
	if not boil_paid(c, id, "wall") or not t.check(not c.posts.is_empty() and c.struck.is_empty(), "wall raised in front, still untouched"):
		return null
	var at: Vector3 = c.posts[c.posts.size() >> 1]
	if counter != "":
		pairs_of(m).touch(counter, "bolt", at + UP * 0.69)
	f.teleport(at + Vector3(0.14, 0.0, 0.0), true)
	return c


func flying_counter(id: String, order: String, school: String, event: String) -> void:
	var m := await duel()
	await lane(m, 7.6, 5.0)
	var f := m.wizard(1).f
	var landed := edge_report(m, f, order)
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if boil_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), "live swept body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var before := p.vel
		pairs_of(m).touch(school, "bolt", p.pos + UP * 4.1)
		t.check(not marks.has(event), "distant contact does nothing")
		pairs_of(m).touch(school, "bolt", p.pos)
		t.check(marks.has(event), "counter intersects a real flight")
		if event == "blunted":
			t.check(before.angle_to(p.vel) > 0.4 and p.vel.length() < before.length(), "earth blunts and turns the crescent")
		await Kit.steps(self, HZ)
		match event:
			"blunted", "swallowed":
				t.check(landed.is_empty() and not marks.has("paid_off"), "the body never reaches its former target")
			"unbound":
				t.check(landed.size() == 1 and landed[0].h.kind == "cut" and not landed[0].h.has_meta(&"pure_edge") and marks.has("ordinary"), "a plain blade survives")
			"sheathed":
				t.check(landed.size() == 1 and landed[0].h.kind == "blunt" and not landed[0].h.can_sever and not marks.has("seam"), "only the push reaches him")
	await Kit.close(self, m)
