extends "res://tests/force_heat_kit.gd"
const BATCH := ["through_blow"]


func test_through_blow_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.through_blow), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "earth+arcane")
	await forms_on_a_man(BATCH)


func test_through_blow_moving_beast() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("through_blow")


func test_through_blow_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("through_blow")


func test_through_blow_palm() -> void:
	await coat_contact("through_blow", "hammer")


func test_through_blow_choice() -> void:
	await casting_reason("earth+arcane")


func test_through_blow_freehand() -> void:
	await noisy_bolts(BATCH)


func test_through_blow_real_crosswind() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var target := m.wizard(1).f
	var c := await cast_pair(m, BOOK.through_blow, "bolt", target.torso.global_position)
	if boil_paid(c, "through_blow", "bolt") and t.check(not c.thrown.is_empty(), "stone in motion"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		var before := p.vel
		t.check(is_equal_approx(p.mass_kg, float(Grammar.element("earth").mass)) and not p.can_sever, "the full physical share")
		pairs_of(m).touch("air", "burst", p.pos)
		t.check(marks.has("deflected") and p.vel.angle_to(before) > 0.6, "the air really changes the trajectory")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off"), "the rival is clear after a crosswind")
	await Kit.close(self, m)


func _front(f: Fighter) -> Vector3:
	var near := Vector3.INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.alive_count <= 0:
			continue
		if p.global_position.y <= 0.33:
			continue
		# The extreme X and the centre Y/Z of a rotated limb need not
		# lie on the same face. Use a point that belongs to the limb.
		var local_box := AABB(-p.half_ext, p.half_ext * 2.0)
		for i in 8:
			var corner := p.to_global(local_box.get_endpoint(i))
			if corner.x < near.x:
				near = corner
	return near


func _wall_trial(thick: bool, clear: bool, cut: bool) -> void:
	var m := await duel()
	await lane(m, 7.5, 5.0)
	var f := m.wizard(1).f
	# lane() turned him toward the caster only four steps ago. Let
	# him stand side-on with his free shoulder toward the slab before
	# measuring its position, then keep both him and the slab live.
	aim_at(m, f.torso.global_position + Vector3.FORWARD * 6.0, 1)
	await Kit.steps(self, HZ)
	var a := _front(f)
	var shape := BoxShape3D.new()
	var depth := Tuning.f("combo.through_blow.depth_m") + 0.46 if thick else 0.42
	shape.size = Vector3(depth, 2.46, 2.68)
	var spot := Vector3(a.x - (0.93 if clear else 0.084) - depth * 0.5, 0.0, a.z)
	var b := Breakable.make(m.court, "ac_low_wall", "stone", spot, 0.0, shape, UP * 1.23, [], {}, false, 2.0)
	b.has_chunk_model = false
	await Kit.steps(self, 3)
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, limb: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "earth+arcane":
			hits.append({"p":limb, "J":h.momentum(), "cut":h.can_sever}))
	var c := await cast_pair(m, BOOK.through_blow, "bolt", spot + UP * clampf(a.y, 0.58, 1.69))
	if boil_paid(c, "through_blow", "bolt") and t.check(not c.thrown.is_empty(), "thrown rock"):
		var marks: Dictionary = c.told
		var limit := float(c.budget) * Tuning.f("combo.payload_share")
		if cut:
			var rock: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("space", "bolt", rock.pos)
			t.check(marks.has("unbound") and rock.in_flight(), "Space strips the force, the rock keeps flying")
		t.check(await until(HZ, func(): return is_instance_valid(b) and b.hp < b.hp_max), "the real masonry takes ordinary damage")
		await Kit.steps(self, 16)
		t.check(is_instance_valid(b) and not b.broken, "the slab is still cover")
		if clear or thick or cut:
			t.check(hits.is_empty() and not marks.has("through") and not marks.has("paid_off"), "air gap, depth and Space each break the transfer %s" % [marks.keys()])
			if clear:
				t.check(marks.has("rang"), "ordinary thin cover still rang")
			if thick:
				t.check(marks.has("insulated"), "the ray stopped in stone")
		elif t.check(marks.has("through") and hits.size() == 1, "one actual contact through the slab %s" % [marks.keys()]):
			t.check(hits[0].p == marks.through and not hits[0].cut and float(hits[0].J) <= limit + 0.01, "the leaning limb alone receives the payload")
	await Kit.close(self, m)


func test_through_blow_leaning_limb() -> void:
	await _wall_trial(false, false, false)


func test_through_blow_air_gap() -> void:
	await _wall_trial(false, true, false)


func test_through_blow_thickness() -> void:
	await _wall_trial(true, false, false)


func test_through_blow_space() -> void:
	await _wall_trial(false, false, true)


func test_through_blow_later_impact_rings_a_real_wall() -> void:
	var m := await duel()
	await lane(m, 9.1, 5.0)
	var a := m.wizard(0).f.torso.global_position
	var b := m.wizard(1).f.torso.global_position
	var c := await cast_pair(m, BOOK.through_blow, "wall", a.lerp(b, 0.47).slide(UP))
	if boil_paid(c, "through_blow", "wall"):
		var marks: Dictionary = c.told
		t.check(not is_instance_valid(c.slab) and c.struck.is_empty(), "the warning is not solid")
		if t.check(await until(HZ, func(): return marks.has("soundboard")) and is_instance_valid(c), "clear split slab"):
			var art := []
			c.paint(art)
			t.check(art.size() > 90 and not marks.has("rang"), "a quiet slab before the next impact")
			var shot := stone_at(m, a)
			t.check(shot != null and await until(HZ, func(): return marks.has("rang")), "a new incoming shot rings the real prop")
			t.check(not marks.has("through"), "neither duellist touches its back")
	await Kit.close(self, m)


func test_through_blow_checks_an_actual_creature_at_the_fist() -> void:
	await boil_director_contact("through_blow")
