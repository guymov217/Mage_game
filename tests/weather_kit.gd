extends "res://tests/return_kit.gd"


func weather_bot(first: bool) -> void:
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
			var pair := "air+gravity" if first else "gravity+air"
			t.eq(_choice(m, me, foe, pair), "" if first else "bolt", "quiet boots beyond the cone")
			foe.airborne = true
			t.eq(_choice(m, me, foe, pair), "", "no foot to mark")
			foe.airborne = false
			foe.drawing = true
			t.eq(_choice(m, me, foe, pair), "beam" if first else "bolt", "long lane or overhead mark")
			foe.drawing = false
			foe.pos = me.pos + axis * 5.1
			foe.vel = axis * 4.2
			t.eq(_choice(m, me, foe, pair), "bolt" if first else "wall", "a runner in range")
			foe.airborne = true
			t.eq(_choice(m, me, foe, pair), "", "a jump is not a run")
			foe.airborne = false
			foe.pos = me.pos + axis * 2.32
			t.eq(_choice(m, me, foe, pair), "nova" if first else "burst", "close beats near")
			foe.ward = true
			t.eq(_choice(m, me, foe, pair), "" if first else "burst", "a front Ward covers only the gust")
	await Kit.close(self, m)


func weather_obstacle(court: Courtyard, pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var block := BoxShape3D.new()
	block.size = size
	shape.shape = block
	body.add_child(shape)
	body.collision_layer = VoxelPart.LAYER_WORLD
	court.add_child(body)
	body.global_position = pos
	return body


func guarded_caster(id: String, pair: String) -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var hits := quarry_hits(m, f, pair)
	var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
	if winter_paid(c, id, "bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		t.check(RuneTrap.claim_control(f, 1.0), "a previous spell already claimed the control")
		await Kit.steps(self, HZ)
		t.check(notes.has("front") and not notes.has("control") and not notes.has("tipped") and not notes.has("pressed"), "existing immunity keeps both feet")
		t.eq(hits.size(), 1, "the same first pressure blow")
		check_quarry_cap(hits, budget)
	await Kit.close(self, m)
