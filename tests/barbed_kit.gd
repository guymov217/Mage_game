extends "res://tests/etch_kit.gd"


func barbed_bot(pair: String) -> void:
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
			var steel := pair == "blades+alchemy"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			t.eq(offer.call(), "bolt", "a distant target")
			foe.vel = axis * 4.1
			t.eq(offer.call(), "bolt", "lead a distant runner")
			foe.vel = Vector3.ZERO
			foe.ward = true
			t.eq(offer.call(), "", "a front pane stops both")
			foe.ward = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "", "no opportunity in the open")
			foe.vel = axis * 4.2
			var intercept := "wall"
			t.eq(offer.call(), intercept, "intercept a moving rival")
			foe.airborne = true
			t.eq(offer.call(), "", "a running trap requires ground underfoot")
			foe.airborne = false
			foe.vel = Vector3.ZERO
			var cover := flue_cover(m.court, foe.pos + axis * 0.78, Vector3(0.14, 1.56, 0.9))
			await Kit.steps(self, 3)
			t.eq(offer.call(), "" if steel else "raise", "only a raised face benefits from pinning him against cover")
			cover.queue_free()
			await Kit.steps(self, 3)
			foe.vel = axis * 4.2
			foe.pos = me.pos + axis * 2.31
			t.eq(offer.call(), "nova" if steel else "burst", "close outranks a crossing")
			foe.ward = true
			t.eq(offer.call(), "", "no close recipe through a Ward")
	await Kit.close(self, m)


func unmake_edge(id: String, subject: String) -> void:
	var m := await duel()
	await lane(m, 7.8, 5.0)
	var c := await cast_pair(m, BOOK[id], "bolt", m.wizard(1).f.torso.global_position)
	if windy_paid(c, id, "bolt") and t.check(not c.thrown.is_empty(), "launched physical body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		var v := p.vel
		t.check(p.in_flight() and p.school == subject, "real ordered missile")
		if subject == "blades":
			pairs_of(m).touch("earth", "bolt", p.pos)
			t.check(notes.has("blunted") and p.vel.length() < v.length() and p.vel.angle_to(v) > 0.08, "stone turns and blunts the crescent")
		else:
			pairs_of(m).alchemy_contact(p.pos)
			t.check(notes.has("deflected") and p.vel.angle_to(v) > 0.08, "reversed alchemy turns the bead")
		await Kit.steps(self, HZ)
		t.check(not notes.has("sewn") and not notes.has("spurred"), "no distant phantom patch after a deflection")
	await Kit.close(self, m)
