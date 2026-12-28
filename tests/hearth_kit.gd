extends "res://tests/return_kit.gd"


func hearth_bot(fire: bool) -> void:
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
			var pair := "fire+gravity" if fire else "gravity+fire"
			t.eq(_choice(m, me, foe, pair), "bolt", "grounded and far")
			foe.airborne = true
			t.eq(_choice(m, me, foe, pair), "", "do not prepare a breach overhead")
			foe.airborne = false
			foe.pos = me.pos + axis * 5.1
			t.eq(_choice(m, me, foe, pair), "" if fire else "bolt", "a stationary foot can be marked")
			foe.drawing = not fire
			foe.vel = Vector3.ZERO if not fire else axis * 4.2
			t.eq(_choice(m, me, foe, pair), "wall" if fire else "raise", "lifted pen or crossing foot")
			foe.pos = me.pos + axis * 2.32
			t.eq(_choice(m, me, foe, pair), "nova" if fire else "burst", "close beats near")
			foe.ward = true
			t.eq(_choice(m, me, foe, pair), "" if fire else "burst", "only the overhead drop beats the front Ward")
	await Kit.close(self, m)


func free_once(id: String) -> void:
	var m := await duel()
	await lane(m, 7.5, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "wall", foot_of(f) - Vector3.RIGHT * 1.83)
	if winter_paid(c, id, "wall"):
		var events: Dictionary = c.told
		var fid := f.get_instance_id()
		if t.check(await until(HZ * 2, func(): return events.has("caught")), "an actual pull granted"):
			t.check(c.lasting and c.wells.size() >= 3 and c.pulls.size() == 1 and c.timed.get(fid) == 1, "one control for all adjacent wells")
			var q: Dictionary = c.pulls[fid].well
			var toward: Vector3 = (q.mid - f.torso.global_position).slide(UP).normalized()
			var before := f.torso.linear_velocity.dot(toward)
			await Kit.steps(self, HZ / 5)
			t.check(f.torso.linear_velocity.dot(toward) > before + 0.08 or f.reel_v.dot(toward) > 0.08, "measurably pulled inside")
			pairs_of(m).touch("levitation", "burst", f.torso.global_position)
			t.check(events.has("lifted") and c.pulls.is_empty() and not c.wells.is_empty(), "freed before the heat goes out")
			f.teleport(q.at + Vector3.RIGHT * 1.21, true)
			await Kit.steps(self, HZ / 4)
			t.check(c.pulls.is_empty() and c.timed.has(fid), "the next well cannot take the same body")
	await Kit.close(self, m)


func preguarded(id: String) -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[id], "wall", foot_of(f) - Vector3.RIGHT * 1.74)
	if winter_paid(c, id, "wall"):
		t.check(RuneTrap.claim_control(f, 0.85), "earlier spell holds the control grant")
		await Kit.steps(self, HZ)
		t.check(not c.wells.is_empty() and c.pulls.is_empty() and not c.told.has("caught"), "well honours existing immunity")
	await Kit.close(self, m)
