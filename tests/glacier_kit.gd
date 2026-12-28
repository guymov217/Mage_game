extends "res://tests/gravity_kit.gd"


func glacier_bot(first: bool) -> void:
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
			var pair := "ice+gravity" if first else "gravity+ice"
			var choice := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						t.check(not row.get("instant", false), "allow time for the shard or the mark")
						return row.form
				return ""
			t.eq(choice.call(), "bolt", "a stationary foot across the room")
			foe.ward = true
			t.eq(choice.call(), "" if first else "bolt", "only the icicle falls behind the Ward")
			foe.ward = false
			foe.airborne = true
			t.eq(choice.call(), "bolt" if first else "", "the direct shard can fly up")
			foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			t.eq(choice.call(), "" if first else "bolt", "only a drop for a quiet foot this near")
			foe.vel = axis * 4.2
			t.eq(choice.call(), "wall", "close the runner's lane")
			foe.airborne = true
			t.eq(choice.call(), "", "a jump is not a run")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.32
			t.eq(choice.call(), "nova" if first else "burst", "make space at close range")
			foe.ward = true
			t.eq(choice.call(), "" if first else "burst", "the Ward turns away the ice front")
	await Kit.close(self, m)


func glacier_checks(id: String, key: String) -> void:
	for ally: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.2, 5.0)
		var f := m.wizard(1).f
		if ally:
			for body: Fighter in [f, m.wizard(0).f]:
				body.set_meta(&"duel_side", 0)
				body.set_meta(&"duel_players", 4)
		var hits := gravity_hits(m, f, key)
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if windy_paid(c, id, "bolt"):
			var marks: Dictionary = c.told
			var limit: float = c.budget
			if not ally:
				t.check(RuneTrap.claim_control(f, 1.04), "an earlier spell holds control")
			await Kit.steps(self, HZ)
			t.check(not marks.has("caught") and not marks.has("shoulder"), "no second control or allied lock")
			if ally:
				t.check(hits.is_empty() and not marks.has("paid_off"), "an ally stays intact")
			elif t.check(hits.size() == 1 and marks.has("paid_off"), "a paid pressure wound"):
				var h: HitEvent = hits[0].h
				t.check(h.kind == "stab" and not h.can_sever and h.momentum() > 0.0 and h.momentum() <= limit and f.alive, "one bounded physical puncture")
		await Kit.close(self, m)
