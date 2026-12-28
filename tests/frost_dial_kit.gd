extends "res://tests/bound_ice_kit.gd"


func frost_bot(seed_: bool) -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.6, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "real bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "reaction first")
		var foe: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(foe.has("drawing") and foe.has("ward"), "true delayed sight"):
			var axis := ((foe.pos as Vector3) - (me.pos as Vector3)).normalized()
			foe.merge({"airborne": false, "vel": Vector3.ZERO, "ward":false, "drawing":false, "down":false}, true)
			var pair := "ice+time" if seed_ else "time+ice"
			t.eq(_choice(m, me, foe, pair), "", "no opening at a distance")
			if seed_:
				foe.vel = axis * 5.1
			else:
				var pool: Dictionary = pairs_of(m).water_floor.lay(foot_of(m.wizard(0).f), 0.75, 1.0)
				t.check(not pool.is_empty(), "a real wet floor is visible")
			t.eq(_choice(m, me, foe, pair), "bolt", "runner or water")
			if seed_:
				foe.airborne = true
				t.eq(_choice(m, me, foe, pair), "", "no visible strides")
				foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			foe.drawing = true
			t.eq(_choice(m, me, foe, pair), "beam", "a visible pen in range")
			foe.pos = me.pos + axis * 2.35
			t.eq(_choice(m, me, foe, pair), "burst" if seed_ else "nova", "close counter")
			foe.ward = true
			t.eq(_choice(m, me, foe, pair), "", "respect the Ward")
	await Kit.close(self, m)


func frost_friends(id: String) -> void:
	var m := await duel()
	await lane(m, 2.13, 5.0)
	var ally := m.wizard(1).f
	winter_friend(m.wizard(0).f)
	winter_friend(ally)
	var c := await cast_pair(m, BOOK[id], "nova", ally.torso.global_position)
	if winter_paid(c, id, "nova"):
		await Kit.steps(self, HZ / 4)
		t.check(not c.struck.has(ally.get_instance_id()) and not c._given.has(ally.get_instance_id()), "no friendly stab")
	await Kit.close(self, m)


func frost_story_coat(id: String) -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[id])
	if winter_paid(c, id, "imbue"):
		var events: Dictionary = c.told
		f.teleport(a.pos().slide(UP) + a.brain.gaze_axis().slide(UP).normalized() * 1.42, true)
		await Kit.steps(self, 3)
		f.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		t.check(events.has("shed") and c.struck.is_empty() and c.lasting, "a real creature contact never nests a hit")
		await Kit.steps(self, 8)
		if id == "frost_seed":
			t.check(c.coat > 0.0 and not events.has("barb") and not events.has("paid_off"), "a bite is not a lodged blade")
		else:
			t.check(events.has("paid_off") and events.paid_off == a and c.coat <= 0.0, "the toad's own contact reaches its own body")
	await shut(d)
