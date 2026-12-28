extends "res://tests/flue_kit.gd"


func mouth_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": false, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "still, distant foot")
		foe.ward = true
		t.eq(offer.call(), "bolt" if key.begins_with("space+") else "", "exit can bypass a forward pane")
		foe.ward = false
		foe.airborne = true
		t.eq(offer.call(), "", "wait for firm ground")
		foe.airborne = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "stationary target on the lane")
		foe.vel = Vector3.RIGHT * 4.91
		t.eq(offer.call(), "wall", "close a crossing")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		t.eq(offer.call(), "nova", "surround a rush")
	await Kit.close(self, m)


func mouth_ward(id: String, key: String) -> void:
	for turn: bool in ([false] if id == "cascade" else [false, true]):
		var m := await duel()
		await lane(m, 5.9, 5.0)
		var me := m.wizard(0).f
		var hits := gravity_hits(m, me, key)
		var ci := m.court.caster
		ci.press(1 - ci.wand_hand())
		await Kit.steps(self, 20)
		var c := await rival_casts(m, BOOK[id])
		if windy_paid(c, id, "bolt") and t.check(c.marks.size() == 1, "one readable exit"):
			var notes: Dictionary = c.told
			var q: Dictionary = c.marks[0]
			var g: Dictionary = q.gate
			if turn:
				aim_at(m, q.exit)
			await Kit.steps(self, HZ)
			t.check(g.passes == 1 and notes.has("ward") == turn, "shield faces the actual direction of arrival")
			t.check(hits.size() == (0 if turn else 1) and notes.has("paid_off") != turn, "one wound or a real Ward")
		ci.unpress(1 - ci.wand_hand())
		await Kit.close(self, m)


func mouth_warning(id: String, key: String) -> void:
	for mode: String in ["step", "seal", "roof"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, key)
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if windy_paid(c, id, "bolt") and t.check(c.marks.size() == 1, "an announced exit"):
			var notes: Dictionary = c.told
			var q: Dictionary = c.marks[0]
			var saved: Vector3 = q.exit
			var art := []
			c.paint(art)
			t.check(art.size() > 68 and is_equal_approx(float(q.due) - float(q.born), Tuning.f("combo.space_exit_telegraph_s")), "full visible warning")
			await Kit.steps(self, HZ / 5)
			t.check(q.gate.passes == 0 and hits.is_empty(), "no early press")
			match mode:
				"step":
					f.teleport(q.at + Vector3.FORWARD * 3.4, true)
				"seal":
					pairs_of(m).touch("arcane", "bolt", q.exit)
				"roof":
					flue_cover(m.court, q.exit, Vector3(0.78, 0.44, 0.78))
			await Kit.steps(self, HZ)
			t.check(q.exit == saved and hits.is_empty() and not notes.has("paid_off"), "no hidden tracking or through-cover hit")
			t.eq(q.gate.passes, 1 if mode == "step" else 0, "only an open mouth spends")
			if mode == "seal":
				t.check(notes.has("sealed"), "Arcane closes the observed exit")
			if mode == "roof":
				t.check(notes.has("blocked_exit"), "fresh cover rechecked on release")
		await Kit.close(self, m)


func payload_deflected(id: String, school: String) -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if windy_paid(c, id, "bolt") and t.check(c.thrown.size() == 1, "single real bolt"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var initial := p.vel
		pairs_of(m).touch(school, "bolt", p.pos)
		var changed := p.vel
		pairs_of(m).touch(school, "bolt", p.pos)
		t.check(notes.has("deflected") and initial.angle_to(p.vel) > 0.48 and p.vel == changed, "one real deflection")
		await Kit.steps(self, HZ)
		t.check(not notes.has("paid_off"), "the original target is clear")
	await Kit.close(self, m)
