extends "res://tests/force_heat_kit.gd"
const BATCH := ["kiln"]


func test_kiln_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.kiln), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "time+fire")
	await forms_on_a_man(BATCH)


func test_kiln_walking_beast() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("kiln")


func test_kiln_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("kiln")


func test_kiln_coat() -> void:
	await coat_contact("kiln", "baked")


func test_kiln_choices() -> void:
	await casting_reason("time+fire")


func test_kiln_noisy_hand() -> void:
	await noisy_bolts(BATCH)


func test_kiln_flight_counter() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var c := await cast_pair(m, BOOK.kiln, "bolt", m.wizard(1).f.torso.global_position)
	if boil_paid(c, "kiln", "bolt") and t.check(not c.thrown.is_empty(), "the amber missile exists"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("chaos", "bolt", p.pos)
		t.check(marks.has("popped") and not p.in_flight(), "Chaos takes the whole time body")
		await Kit.steps(self, HZ)
		t.check(not marks.has("oven") and not marks.has("paid_off"), "no delayed landing after the pop")
	await Kit.close(self, m)


func _hot(m: DuelMatch, cold := false) -> Node:
	await lane(m, 6.3, 5.0)
	var f := m.wizard(1).f
	if cold:
		Matter.current.wet_part(f.torso, 1.0)
		Matter.current.add_part(f.torso, "cold", 1.0)
		ClothLayer.soak(f, f.torso, f.torso.global_position, 1.0)
		ClothLayer.frost(f, f.torso, f.torso.global_position, 1.0)
	var c := await cast_pair(m, BOOK.kiln, "bolt", f.torso.global_position)
	if not boil_paid(c, "kiln", "bolt"):
		return null
	var marks: Dictionary = c.told
	if not t.check(await until(HZ, func(): return marks.has("oven") and marks.has("baked")) and is_instance_valid(c), "a paid oven lands %s" % [marks.keys()]):
		return null
	return c


func test_kiln_real_heat_leave_rim_and_single_lease() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _hot(m)
	if c != null:
		var marks: Dictionary = c.told
		var art := []
		c.paint(art)
		if t.check(await until(HZ / 2, func(): return marks.has("roasted")), "a hot contact without waiting for slow time"):
			t.check(art.size() > 105 and marks.has("time_slow") and c.clockwork.speed(f) < 1.0, "amber volume with an effective lease")
			t.check(Fire.is_burning(f) or ClothLayer.burning(f), "the fire is live")
			var at: Vector3 = marks.oven
			t.check(c.clockwork.rate(at, true) < 1.0 and c.clockwork.rate(at + Vector3.FORWARD * 3.72, true) == 1.0, "only crossing projectiles feel this oven")
			f.teleport(foot_of(f) + Vector3.FORWARD * 3.14, true)
			await Kit.steps(self, 8)
			t.check(c.clockwork.speed(f) == 1.0 and not f.has_meta(&"hour_grip"), "step out without a lingering movement penalty")
			t.check(c._given[f.get_instance_id()] <= c.budget, "bounded impact")
	await Kit.close(self, m)


func test_kiln_chaos_pops_a_landed_oven() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _hot(m)
	if c != null:
		var at: Vector3 = c.told.oven
		t.check(c.clockwork.rate(at) < 1.0 and f.has_meta(&"hour_grip"), "the clock started")
		pairs_of(m).touch("chaos", "bolt", at)
		t.check(c.told.has("popped") and c.clockwork.rate(at) == 1.0 and not f.has_meta(&"hour_grip"), "the real lease was cancelled")
	await Kit.close(self, m)


func test_kiln_wet_cloth_buys_a_beat_second_soak_wins() -> void:
	var m := await duel()
	var f := m.wizard(1).f
	var c := await _hot(m, true)
	if c != null:
		var marks: Dictionary = c.told
		if t.check(await until(HZ / 2, func(): return marks.has("dried")), "the frozen wet coat thawed"):
			var state := Matter.current.read(f.torso)
			t.check(state.cold < 0.09 and state.wet < 0.09 and not marks.has("roasted"), "a wet coat absorbs the first beat")
			await Kit.steps(self, HZ / 5)
			pairs_of(m).touch("water", "bolt", marks.oven)
			t.check(marks.has("quenched") and c.clockwork.rate(marks.oven) < 1.0, "water ends the heat but leaves the time shell")
			await Kit.steps(self, HZ / 2)
			t.check(not marks.has("roasted") and not Fire.is_burning(f) and not ClothLayer.burning(f), "no fresh fire after the second soak")
	await Kit.close(self, m)


func test_kiln_wood_crossing_a_slow_pane() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.kiln, "wall", a.lerp(b, 0.47).slide(UP))
	if boil_paid(c, "kiln", "wall"):
		var marks: Dictionary = c.told
		t.check(not marks.has("oven") and c.struck.is_empty(), "the warning precedes the slow field")
		if t.check(await until(HZ, func(): return marks.has("oven")), "the field opened"):
			var p := stone_at(m, a, "nature")
			if t.check(p != null and p.mat == "wood_stake", "an incoming wooden projectile"):
				var initial_wet := p.wet
				t.check(initial_wet > 0.0 and p.heat == 0.0, "a normal Nature bolt starts damp")
				if t.check(await until(HZ, func(): return p.wet < initial_wet), "the oven starts drying the wood"):
					t.check(p.in_flight() and p.wet > 0.0 and p.heat == 0.0, "drying takes time before ignition")
				if t.check(await until(HZ, func(): return marks.has("hot_shot")), "the actual stake takes heat"):
					t.check(marks.hot_shot == p.id and p.wet == 0.0, "only the same dry stake can catch fire")
					var first := p.pos
					var speed := p.vel.length()
					await Kit.steps(self, 4)
					t.check(p.heat > 0.0 and first.distance_to(p.pos) < speed * 3.3 / HZ, "its path slowed as its heat rose")
	await Kit.close(self, m)


func test_kiln_drenched_stake_leaves_before_it_can_light() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.kiln, "wall", a.lerp(b, 0.47).slide(UP))
	if boil_paid(c, "kiln", "wall"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("oven")), "the oven opened"):
			var shooter := m.wizard(1).f
			var origin := shooter.torso.global_position
			var p := SpellPhysics.bolt({"cast": 992, "school": "nature", "from": origin + origin.direction_to(a) * 0.7,
				"to": a, "size": 1, "charge": 1.0, "caster": shooter, "draw": false, "speed": 30.0, "J": 24.0})
			if t.check(p != null and p.mat == "wood_stake", "a real incoming stake"):
				p.wet = 1.0
				if t.check(await until(HZ, func(): return p.wet < 1.0), "soaked stake entered the active oven"):
					t.check(p.in_flight() and c._inside(p.pos), "actual entry from outside")
					var left := await until(HZ / 2, func(): return p.in_flight() and not c._inside(p.pos))
					t.check(left and p.wet > 0.0 and p.heat == 0.0 and not marks.has("hot_shot"), "still damp after the crossing")
					var remaining := p.wet
					await Kit.steps(self, 2)
					t.check(p.wet == remaining and p.heat == 0.0, "no further heating beyond the rim")
	await Kit.close(self, m)


func test_kiln_bakes_the_existing_mud_floor() -> void:
	var m := await duel()
	await lane(m, 9.4, 5.0)
	var at := Vector3(0.25, 0.0, 5.0)
	var mud := await cast_pair(m, BOOK.mud_pool, "bolt", at)
	if boil_paid(mud, "mud_pool", "bolt") and t.check(await until(HZ, func(): return is_instance_valid(mud) and not mud.bog.cells.is_empty()), "a real mud bed"):
		var c := await cast_pair(m, BOOK.kiln, "bolt", at)
		if boil_paid(c, "kiln", "bolt"):
			var marks: Dictionary = c.told
			t.check(await until(HZ, func(): return marks.has("crust")), "the dry crust replaced wet mud")
			t.check(is_instance_valid(mud) and mud.told.has("baked") and mud.bog.cells.values().any(func(q): return float(q.s) <= 0.0), "its original cells changed")
	await Kit.close(self, m)


func test_kiln_coat_real_creature_and_stray() -> void:
	await boil_director_contact("kiln")
