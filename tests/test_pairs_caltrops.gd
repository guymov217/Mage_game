extends "res://tests/ember_bones_kit.gd"
const BATCH := ["caltrops"]


func test_caltrops_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.caltrops), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "necromancy+ice")
	await forms_on_a_man(BATCH)


func test_caltrops_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("caltrops")


func test_caltrops_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await ward_bones("caltrops")


func test_caltrops_bot() -> void:
	await bone_decision("necromancy+ice", true)


func test_caltrops_one_crossing_then_fire_opens_the_lane() -> void:
	var m := await duel()
	await lane(m, 5.5, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.caltrops, "bolt", f.torso.global_position)
	if bone_paid(c, "caltrops", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("scattered")), "a real bone spear scattered foot traps"):
			var a: Vector3 = c.beds[0].at
			f.teleport(a + Vector3.RIGHT * 0.29, true)
			if t.check(await until(HZ, func(): return marks.has("sole")), "landed on sharp points"):
				var before: float = c._given[f.get_instance_id()]
				f.teleport(a + Vector3.FORWARD * 2.82, true)
				await Kit.steps(self, 21)
				f.teleport(a + Vector3.RIGHT * 0.23, true)
				await Kit.steps(self, 28)
				t.check(c.crossed.size() == 1 and is_equal_approx(before, c._given[f.get_instance_id()]), "no repeated foot wound or slow")
				pairs_of(m).touch("fire", "burst", a)
				t.check(not c.hazard(a).is_finite() and c.beds.is_empty(), "the points melt")
	await Kit.close(self, m)


func test_caltrops_swing_leaves_glass_and_life_leaves_no_barbs() -> void:
	var m := await lab_match(BOOK.caltrops)
	await lane(m, 5.8, 5.0)
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.64
	bone_at(m.court, at)
	var c := await cast_pair(m, BOOK.caltrops, "raise", at)
	if bone_paid(c, "caltrops", "raise") and t.check(is_instance_valid(c.walker), "actual bone became a raised figure"):
		var marks: Dictionary = c.told
		var f := m.wizard(1).f
		var impacts := []
		m.court.hits.landed.connect(func(h: HitEvent, body: Fighter, _limb: VoxelPart, _result: Dictionary):
			if body == f and h.get_meta(&"pair", "") == "necromancy+ice":
				impacts.append(h.momentum()))
		if t.check(await until(3 * HZ, func(): return marks.has("swing")), "skeleton reached its rival"):
			t.check(marks.has("swing_at") and c.walker.palm.distance_to(marks.swing_at) < 0.19, "the fist met the body before the ice appeared")
			await Kit.steps(self, 7)
			t.check(impacts.size() == 1 and impacts[0] > 0.0, "one blow with momentum, no second thorn hit")
			t.check(marks.has("slick") and c.ice != null, "the swing freezes the footing")
			pairs_of(m).touch("life", "burst", c.walker.global_position + UP)
			t.check(c.beds.is_empty() and marks.has("dust") and not is_instance_valid(c.walker), "Life clears the frame without needles")
	await Kit.close(self, m)


func test_caltrops_break_a_standing_rib_from_range() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.79
	var c := await cast_pair(m, BOOK.caltrops, "wall", at)
	if bone_paid(c, "caltrops", "wall"):
		await Kit.steps(self, HZ)
		if t.check(not c.bars.is_empty(), "real rib cover"):
			var a: Vector3 = c.bars[c.bars.size() / 2].global_position
			var before := int(c.bars.size())
			stone_at(m, a)
			t.check(await until(HZ, func(): return c.bars.size() < before), "stone breaks a rib")
			t.check(c.hazard(a).is_finite() and not c.beds.is_empty(), "broken cover turns into needles")
	await Kit.close(self, m)


func test_caltrops_sidestep_inside_reach_leaves_no_ice() -> void:
	var m := await lab_match(BOOK.caltrops, {"foe":"still"})
	await lane(m, 5.8, 5.0)
	var at := foot_of(m.wizard(0).f) + Vector3.RIGHT * 2.64
	bone_at(m.court, at)
	var c := await cast_pair(m, BOOK.caltrops, "raise", at)
	if bone_paid(c, "caltrops", "raise") and t.check(is_instance_valid(c.walker), "summoned from paid stock"):
		var marks: Dictionary = c.told
		var f := m.wizard(1).f
		if t.check(await until(3 * HZ, func(): return marks.get("thrust") == f), "the skeleton commits to its target"):
			var w: Node3D = c.walker
			var forward: Vector3 = w.face
			f.teleport(w.global_position - forward.cross(UP) * 1.03, true)
			t.check(await until(HZ / 2, func(): return marks.has("miss")), "the fist passes beside the target")
			t.check((w.global_position + UP).distance_to(f.torso.global_position) <= float(c.cfg.reach_m) + 0.19 and w.clear_to(f.torso.global_position), "still inside the old punch radius")
			await Kit.steps(self, HZ / 3)
			t.check(not marks.has("swing") and not marks.has("slick") and not c.struck.has(f.get_instance_id()), "no blow, ice or second attempt")
	await Kit.close(self, m)
