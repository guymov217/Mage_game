extends "res://tests/flue_kit.gd"


func sail_bot(first: bool) -> void:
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
			var pair := "air+space" if first else "space+air"
			var offer := func() -> String:
				for row: Dictionary in m.bot._pairs.reasons(me, foe):
					if row.pair == pair:
						return row.form
				return ""
			t.eq(offer.call(), "beam" if first else "bolt", "stationary target across the room")
			foe.ward = true
			t.eq(offer.call(), "" if first else "bolt", "only a side exit takes on a distant Ward")
			foe.ward = false
			foe.vel = axis * 4.31
			t.eq(offer.call(), "", "no distant runner under a stationary chime")
			foe.vel = Vector3.ZERO
			foe.airborne = true
			t.eq(offer.call(), "", "wait for a foot")
			foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			t.eq(offer.call(), "bolt", "a still foot in the middle lane")
			foe.vel = axis * 4.2
			t.eq(offer.call(), "wall", "across a run")
			foe.pos = me.pos + axis * 2.31
			t.eq(offer.call(), "nova" if first else "burst", "close beats near")
			foe.ward = true
			t.eq(offer.call(), "" if first else "burst", "only the side chimes still threaten")
	await Kit.close(self, m)
