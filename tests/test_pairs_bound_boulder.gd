extends "res://tests/force_heat_kit.gd"
const BATCH := ["bound_boulder"]


func test_bound_boulder_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.bound_boulder), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "arcane+earth")
	await forms_on_a_man(BATCH)


func test_bound_boulder_moving_beast() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("bound_boulder")


func test_bound_boulder_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("bound_boulder")


func test_bound_boulder_palm() -> void:
	await coat_contact("bound_boulder", "thud")


func test_bound_boulder_choice() -> void:
	await casting_reason("arcane+earth")


func test_bound_boulder_freehand() -> void:
	await noisy_bolts(BATCH)


func test_bound_boulder_real_crosswind() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var target := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bound_boulder, "bolt", target.torso.global_position)
	if boil_paid(c, "bound_boulder", "bolt") and t.check(not c.thrown.is_empty(), "stone in motion"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var before := p.vel
		t.check(is_equal_approx(p.mass_kg, float(Grammar.element("earth").mass) * Tuning.f("combo.payload_share")) and not p.can_sever, "the full physical share")
		pairs_of(m).touch("air", "burst", p.pos)
		t.check(marks.has("deflected") and p.vel.angle_to(before) > 0.6, "the air really changes the trajectory")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off"), "the rival is clear after a crosswind")
	await Kit.close(self, m)


func test_bound_boulder_space() -> void:
	await stop_dart("bound_boulder", "space", "swallowed")


func test_bound_boulder_both_can_throw() -> void:
	for rival in [true, false]:
		var m := await duel()
		await lane(m, 6.5, 5.0)
		var f := m.wizard(1).f
		var hits := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _res: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == "arcane+earth":
				hits.append({"p":p, "j":h.momentum(), "mass":h.mass_kg, "kind":h.kind, "sever":h.can_sever}))
		var c := await cast_pair(m, BOOK.bound_boulder, "bolt", f.torso.global_position)
		if boil_paid(c, "bound_boulder", "bolt"):
			var marks: Dictionary = c.told
			var limit := float(c.budget)
			var seen := await until(2 * HZ, func(): return is_instance_valid(c) and not c.laid.is_empty() and not hits.is_empty())
			if t.check(seen, "one resting boulder after a real hit %s" % [marks.keys()]):
				var p: Breakable.Piece = c.laid[0].piece
				var q := p.global_position
				t.check(c.rocks.size() == 1 and hits.size() == 1 and marks.thud == hits[0].p and hits[0].kind == "blunt" and not hits[0].sever, "the blow never splinters")
				t.check(is_equal_approx(hits[0].mass, float(Grammar.element("earth").mass) * Tuning.f("combo.payload_share")) and hits[0].j <= limit + 0.01, "one paid payload mass")
				t.check(p in Breakable.pieces and is_equal_approx(p.mass, Tuning.f("combo.arcane_earth.boulder_mass")) and Debris._lying_n() <= Debris._cap(), "real neutral rubble inside the cap")
				t.check(not c.sees(q - Vector3.RIGHT * 1.18, q + Vector3.RIGHT * 1.18), "the intact boulder stops a sight ray")
				m.wizard(1 if rival else 0).f.teleport(q.slide(UP) + Vector3.RIGHT * (2.56 if rival else -2.56), true)
				await Kit.steps(self, 18)
				var next := await rival_casts(m, BOOK.quarry) if rival else await cast_pair(m, BOOK.quarry, "bolt", f.torso.global_position)
				if boil_paid(next, "quarry", "bolt"):
					t.check(next.told.has("reused") and marks.has("reclaimed"), "the same piece was taken by the throwing seat %s" % [rival])
					await Kit.steps(self, 4)
					t.check(not is_instance_valid(p) and hits.size() == 1, "no duplicate cover or second free impact")
		await Kit.close(self, m)


func test_bound_boulder_beam_rolls_on_the_floor() -> void:
	var m := await duel()
	await lane(m, 7.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bound_boulder, "beam", f.torso.global_position)
	if boil_paid(c, "bound_boulder", "beam"):
		var marks: Dictionary = c.told
		if t.check(not c.train.is_empty(), "a rolling body starts at the caster's feet"):
			var a: Vector3 = c.train.foot
			await Kit.steps(self, 12)
			t.check(not c.train.is_empty() and a.distance_to(c.train.foot) > 0.35 and absf(a.y - c.train.foot.y) < 0.11, "the floor contact travels")
			t.check(await until(2 * HZ, func(): return marks.has("rolled") and marks.has("whole")), "a rolling hit leaves a whole piece")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_bound_boulder_stack_falls_to_stones() -> void:
	var m := await duel()
	await lane(m, 8.7, 5.0)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.bound_boulder, "wall", a.lerp(b, 0.47).slide(UP))
	if boil_paid(c, "bound_boulder", "wall"):
		var marks: Dictionary = c.told
		t.check(c.rocks.is_empty() and c.struck.is_empty(), "no collision before the warning")
		if t.check(await until(HZ, func(): return marks.has("stack")) and is_instance_valid(c), "stone wall grew"):
			t.check(c.rocks.size() >= 2 and c.rocks.all(func(q): return q.stack and q.piece.freeze), "stacked physical boulders")
			var n: int = c.rocks.size()
			t.check(await until(2 * HZ, func(): return marks.has("loosened")), "the bindings release")
			t.check(c.rocks.size() == n and c.rocks.any(func(q): return not q.piece.freeze), "the same whole stones fall")
	await Kit.close(self, m)


func test_bound_boulder_checks_an_actual_creature_at_the_fist() -> void:
	await boil_director_contact("bound_boulder")
