extends "res://tests/bound_ice_kit.gd"


func quarry_bot(first: bool) -> void:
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
			var pair := "earth+time" if first else "time+earth"
			t.eq(_choice(m, me, foe, pair), "bolt", "grounded and far")
			foe.airborne = true
			t.eq(_choice(m, me, foe, pair), "", "do not prepare a breach overhead")
			foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			t.eq(_choice(m, me, foe, pair), "", "no opening")
			foe.drawing = first
			foe.vel = Vector3.ZERO if first else axis * 4.2
			t.eq(_choice(m, me, foe, pair), "beam" if first else "wall", "lifted pen or crossing foot")
			foe.pos = me.pos + axis * 2.32
			t.eq(_choice(m, me, foe, pair), "burst" if first else "nova", "close beats near")
			foe.ward = true
			t.eq(_choice(m, me, foe, pair), "", "a Ward removes every close tactic")
	await Kit.close(self, m)


func quarry_friends(id: String) -> void:
	var m := await duel()
	await lane(m, 2.13, 5.0)
	var ally := m.wizard(1).f
	winter_friend(m.wizard(0).f)
	winter_friend(ally)
	var c := await cast_pair(m, BOOK[id], "nova", ally.torso.global_position)
	if winter_paid(c, id, "nova"):
		await Kit.steps(self, HZ / 4)
		t.check(not c.struck.has(ally.get_instance_id()) and not c._given.has(ally.get_instance_id()), "no friendly stone")
	await Kit.close(self, m)


func quarry_hits(m: DuelMatch, f: Fighter, order: String) -> Array:
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == order:
			hits.append({"part": p, "J": h.momentum(), "safe": not h.can_sever and h.kind == "blunt"}))
	return hits


func check_quarry_cap(hits: Array, limit: float) -> void:
	var paid := 0.0
	for q: Dictionary in hits:
		t.check(q.safe, "stone never cuts")
		paid += float(q.J)
	t.check(paid > 0.0 and paid <= limit + 0.01, "bounded stone budget, %.2f of %.2f" % [paid, limit])
