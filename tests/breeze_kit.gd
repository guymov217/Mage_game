extends "res://tests/seed_bed_kit.gd"


func breeze_choice(order: String) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 4.15, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "rival has its spellbook"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":(me.pos as Vector3) + Vector3.LEFT * 4.67, "slot":0, "ward":false, "airborne":false,
			"down":false, "drawing":false, "vel":Vector3.LEFT * 5.1, "open_cut":false}
		var first := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "bolt", "wall"]):
				if row.pair == order:
					return str(row.form)
			return ""
		t.eq(first.call(), "wall", "runner crosses the curtain")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		t.eq(first.call(), "nova", "a close runner has priority")
		foe.ward = true
		t.eq(first.call(), "", "no pressure into a ready Ward")
		foe.ward = false
		foe.vel = Vector3.ZERO
		foe.pos = me.pos + Vector3.LEFT * 4.67
		if order == "air+life":
			t.eq(first.call(), "bolt", "short healing cone")
			m.wizard(1).f.torso.bleed = 1.0
			t.check(m.bot._pairs.reasons(me, foe, ["imbue"]).any(func(row): return row.pair == order), "own cut makes the coat worth using")
		else:
			t.eq(first.call(), "", "an open middle lane needs no fan")
			var fog := {"centre":me.pos + Vector3.LEFT * 2.32, "radius":0.73, "density":1.0, "kind":"dust", "t":0.0, "life":1.0}
			m.court.matter.clouds.append(fog)
			t.eq(first.call(), "bolt", "fog over the delayed line makes a fan useful")
			foe.pos = me.pos + Vector3.FORWARD * 4.67
			t.eq(first.call(), "", "an unrelated cloud cannot reveal the current position")
			m.court.matter.clouds.erase(fog)
	await Kit.close(self, m)
