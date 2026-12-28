extends "res://tests/winter_bind_kit.gd"


func backing(m: DuelMatch, f: Fighter, way := Vector3.RIGHT) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.18, 2.94, 3.6)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", foot_of(f) + way * 0.78,
		0.0, shape, UP * 1.47, [], {}, false)
	await Kit.steps(self, 3)
	return b


func bound_bot(spikes: bool) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "pair book"):
		m.bot.set_physics_process(false)
		if spikes:
			await backing(m, m.wizard(0).f, Vector3.LEFT)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		aim_at(m, m.wizard(0).f.torso.global_position, 1)
		var eyes := BotEyes.new(0.0)
		t.check(eyes.see(m.court, m.inputs[1], 10.0).is_empty(), "the first look takes time")
		var seen: Dictionary = eyes.see(m.court, m.inputs[1], 10.0 + eyes.reaction_s).get("foe", {})
		if t.check(seen.has("drawing") and seen.has("ward"), "real delayed sight"):
			var axis := ((seen.pos as Vector3) - (me.pos as Vector3)).normalized()
			seen.merge({"vel": axis * 4.0, "airborne": false, "ward": false, "down": false, "drawing": false}, true)
			var order := "ice+arcane" if spikes else "arcane+ice"
			t.eq(_choice(m, me, seen, order), "bolt", "read a real backing or lead a runner")
			seen.airborne = true
			t.eq(_choice(m, me, seen, order), "", "the opening requires feet on earth")
			seen.airborne = false
			seen.vel = Vector3.ZERO
			seen.pos = me.pos + axis * 5.1
			t.eq(_choice(m, me, seen, order), "", "idle in the open")
			seen.drawing = true
			t.eq(_choice(m, me, seen, order), "beam", "hold the pen arm")
			seen.pos = me.pos + axis * 2.35
			t.eq(_choice(m, me, seen, order), "burst" if spikes else "nova", "choose the close counter")
			seen.ward = true
			t.eq(_choice(m, me, seen, order), "", "a real Ward removes both close choices")
	await Kit.close(self, m)


func _choice(m: DuelMatch, me: Dictionary, seen: Dictionary, order: String) -> String:
	for candidate: Dictionary in m.bot._pairs.reasons(me, seen):
		if candidate.pair == order:
			t.check(not candidate.get("instant", false), "lead the travelled piece")
			return candidate.form
	return ""


func bound_wall(id: String) -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var aim := foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.3
	var c := await cast_pair(m, BOOK[id], "wall", aim)
	if winter_paid(c, id, "wall"):
		await Kit.steps(self, HZ)
		if t.check(c.posts.size() >= 3, "the row has room to stand"):
			var post: Dictionary = c.posts[c.posts.size() >> 1]
			var centre: Vector3 = post.at + UP * 0.92
			var axis: Vector3 = c.flat_aim()
			t.check(is_instance_valid(post.body) and not c.sees(centre - axis, centre + axis), "the bay blocks a real line")
			c.shatter(centre, 0.21)
			t.check(is_instance_valid(post.body) and not c.sees(centre - axis, centre + axis), "force prevents ordinary shattering")
			if id == "impale":
				pairs_of(m).touch("fire", "burn", centre)
			else:
				pairs_of(m).touch("space", "blunt", centre)
				t.check(post.plain and not c.sees(centre - axis, centre + axis), "the ordinary ice still stands")
				c.shatter(centre, 0.21)
			await Kit.steps(self, 3)
			t.check(not is_instance_valid(post.body) and c.sees(centre - axis, centre + axis), "physical gap after counter")
	await Kit.close(self, m)
