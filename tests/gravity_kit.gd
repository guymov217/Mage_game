extends "res://tests/hour_lane_kit.gd"


func gravity_bot(key: String) -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": me.pos + Vector3.LEFT * 8.6, "vel": Vector3.ZERO, "slot": 0,
			"airborne": false, "down": false, "drawing": true, "ward": false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe, ["nova", "wall", "bolt", "beam"]):
				if row.pair == key:
					return row.form
			return ""
		t.eq(offer.call(), "bolt", "clear distant attack")
		foe.ward = true
		t.eq(offer.call(), "bolt" if key.begins_with("gravity+") else "", "only a falling object can bypass Ward")
		foe.ward = false
		foe.airborne = true
		t.eq(offer.call(), "", "save floor effects for landings")
		foe.airborne = false
		foe.drawing = false
		foe.pos = me.pos + Vector3.LEFT * 4.96
		t.eq(offer.call(), "beam", "a stationary target on the lane")
		foe.vel = Vector3.RIGHT * 4.91
		t.eq(offer.call(), "wall", "close a crossing")
		foe.pos = me.pos + Vector3.LEFT * 2.55
		t.eq(offer.call(), "nova", "surround a rush")
	await Kit.close(self, m)


func gravity_hits(m: DuelMatch, f: Fighter, key: String) -> Array:
	var list := []
	m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, part: VoxelPart, _res: Dictionary):
		if target == f and h.get_meta(&"pair", "") == key:
			list.append({"h":h, "part":part}))
	return list


func sky_ward(id: String) -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var me := m.wizard(0).f
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	t.check(DuelWard.held(m.wizard(0)), "the front Ward was up before the falling strike")
	var c := await rival_casts(m, BOOK[id])
	if windy_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ * 2, func(): return marks.has("landed")) and marks.get("paid_off") == me and not marks.has("ward"), "the front shield leaves the ceiling open")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func gravity_warning(id: String, key: String) -> void:
	for mode: String in ["land", "step", "roof", "lift"]:
		if id=="drive_down" and "--diag-cases-only" in OS.get_cmdline_user_args() and OS.get_environment("ORDAN_EL_REPAIR")=="1":
			if mode!="land":
				continue
			print("EL_ONLY drive_down/warning/land")
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m, f, key)
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if windy_paid(c, id, "bolt") and t.check(c.marks.size() == 1, "a fixed mark"):
			var q: Dictionary = c.marks[0]
			var marks: Dictionary = c.told
			var initial: Vector3 = q.at
			var cap: float = c.budget
			var out := []
			c.paint(out)
			t.check(out.size() > 72 and is_equal_approx(float(q.due) - float(q.born), Tuning.f("combo.gravity_drop_delay_s")), "visible shadow and full warning")
			await Kit.steps(self, HZ / 4)
			t.check(hits.is_empty() and not marks.has("landed"), "no early blow")
			match mode:
				"step":
					f.teleport(initial + Vector3.FORWARD * 3.8, true)
				"roof":
					var roof := StaticBody3D.new()
					var shape := CollisionShape3D.new()
					var slab := BoxShape3D.new()
					slab.size = Vector3(2.3, 0.1, 2.3)
					shape.shape = slab
					roof.add_child(shape)
					roof.collision_layer = VoxelPart.LAYER_WORLD
					m.court.add_child(roof)
					roof.global_position = initial + UP * 2.4
				"lift":
					pairs_of(m).touch("levitation", "bolt", initial + UP * 1.33)
			await Kit.steps(self, HZ)
			t.eq(q.at, initial, "the warning does not chase the victim")
			if mode == "land":
				if t.check(hits.size() == 1 and marks.get("paid_off") == f, "one direct fall"):
					var h: HitEvent = hits[0].h
					t.check(h.velocity.y < -1.0 and h.momentum() <= cap + 0.001 and not h.can_sever, "downward momentum inside the paid budget")
				if id == "deluge":
					t.check(marks.has("slam") and not marks.has("breaker"), "centre and breaker are mutually exclusive")
			else:
				t.check(hits.is_empty() and not marks.has("paid_off"), "safe " + mode)
				match mode:
					"step":
						t.check(marks.has("landed"), "the object still lands where marked")
					"roof":
						t.check(marks.has("roof") and not marks.has("landed"), "new roof stops the fall")
					"lift":
						t.check(marks.has("held_up") and not marks.has("landed"), "levitation holds it up")
						if id == "deluge":
							t.check(marks.has("beads") and is_instance_valid(c) and c.beads.size() >= 1, "intercepting droplets")
		await Kit.close(self, m)


func well_ammo(id: String) -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var p := hour_stone(m, mid + Vector3.FORWARD * 0.87 + UP * 0.15)
	var start := p.global_position
	# The water and illusion bodies sweep a volume. Aim beyond the tile but keep
	# the original midpoint and all original travel requirements.
	var aim := mid + Vector3.RIGHT * 0.51 if id in ["maelstrom", "false_wells"] else mid
	var c := await cast_pair(m, BOOK[id], "bolt", aim)
	if windy_paid(c, id, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.get("gathered") == p), "existing ammo caught"):
			t.check(not p.is_in_group(&"ammo") and p.has_meta(&"hour_debris"), "held exactly once")
			if t.check(await until(HZ, func(): return marks.get("stacked") == p), "deposited at the well"):
				t.check(p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris") and p.collision_layer == Breakable.LAYER_RUBBLE, "pickup and cover restored")
				if id == "maelstrom":
					var pool: Dictionary = marks.pool
					t.check(p.global_position.distance_to(pool.at) < 0.23, "actual stock rests at the physical pool")
				if id == "false_wells":
					t.check(marks.has("well") and p.global_position.distance_to(marks.well) < 0.23, "the same stone rests at the only physical well")
					print("WELL_STONE ",start," -> ",p.global_position," mid ",mid," real ",marks.get("well"))
				t.check(p.global_position.distance_to(mid) < 0.44 and p.global_position.distance_to(start) > 0.39, "same stone moved to crater")
	await Kit.close(self, m)
