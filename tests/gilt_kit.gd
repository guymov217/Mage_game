extends "res://tests/wind_lane_kit.gd"


func gilt_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "field guide loaded"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam", "burst"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "beam" if key == "time+blades" else "bolt", "distant opportunity")
		foe.ward = true
		t.eq(offer.call(), "", "hold against Ward")
		foe.ward = false
		foe.drawing = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		var still := "burst" if key == "blades+time" else ("bolt" if key == "time+blades" else "beam")
		t.eq(offer.call(), still, "fitting tool for a steady target")
		foe.vel = Vector3.RIGHT * 4.91
		t.eq(offer.call(), "wall", "block the next stride")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		t.eq(offer.call(), "nova", "make space against a rush")
	await Kit.close(self, m)


func actual_hits(m: DuelMatch, f: Fighter, key: String) -> Array:
	var list := []
	m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, part: VoxelPart, report: Dictionary):
		if target == f and h.get_meta(&"pair", "") == key:
			list.append({"h": h, "part": part, "report": report}))
	return list
