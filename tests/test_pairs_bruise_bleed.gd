extends "res://tests/pair_blood_body_kit.gd"
const BATCH := ["bruise_bleed"]


func test_bruise_bleed_eight_forms_on_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK.bruise_bleed), Eight, "earth+blood in order")
	await forms_on_a_man(BATCH)


func test_bruise_bleed_eight_forms_on_a_moving_toad() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("bruise_bleed")


func test_bruise_bleed_rival_ward_and_turn() -> void:
	await from_the_other_seat(BATCH)
	await ward_and_turn("bruise_bleed", "air")


func test_bruise_bleed_sees_the_wound() -> void:
	await sensed_plan("bruise_bleed", "wall")


func test_bruise_bleed_charges_one_arm_and_tracks_the_actual_grip() -> void:
	await pay_and_grab("bruise_bleed")


func test_bruise_bleed_does_not_spend_a_return_on_a_bystander() -> void:
	await visit_robe("bruise_bleed", false)
	await visit_robe("bruise_bleed", true)


func test_swelling_loses_health_without_a_trail_and_life_alone_closes_it() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bruise_bleed, "bolt", f.torso.global_position)
	if receipt(c, "bruise_bleed"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("swelling")), "the blunt stone connected"):
			var p: VoxelPart = marks.swelling
			var before := f.blood
			t.check(is_zero_approx(sample_flow(p)) and p.runs.is_empty() and p.drips.is_empty(), "no open cut from the crater")
			pairs_of(m).touch("fire", "burn", p.global_position)
			await Kit.steps(self, HZ / 3)
			t.check(f.blood < before and f.blood >= before - 0.65 and p.has_meta(&"deep_bruise"), "slow internal loss despite fire")
			t.check(is_zero_approx(p.bleed + p.artery) and not p.has_meta(&"wind_cut"), "no new external wound")
			pairs_of(m).touch("life", "", p.global_position)
			var after := f.blood
			await Kit.steps(self, HZ / 3)
			t.check(marks.has("mended") and not p.has_meta(&"deep_bruise") and not f.has_meta(&"bruise_cast"), "Life releases this swelling")
			t.check(is_equal_approx(f.blood, after) and after < before, "drain stops with no refund")
	await Kit.close(self, m)


func test_a_real_new_wound_must_open_at_the_bruise_and_expires() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bruise_bleed, "bolt", f.torso.global_position)
	if receipt(c, "bruise_bleed"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("swelling")), "the bruise formed"):
			var p: VoxelPart = marks.swelling
			var other: VoxelPart = f.by_name.shinL if p != f.by_name.shinL else f.by_name.shinR
			var local: Vector3 = c.marks[p.get_instance_id()].local
			other.bleed = 0.7
			other.open_wound(Vector3.ZERO, UP, false)
			t.check(is_equal_approx(sample_flow(other), other.bleed) and not marks.has("opened"), "a different part cannot spurt")
			p.bleed = 0.86
			p.open_wound(local, UP, false)
			t.check(is_equal_approx(sample_flow(p), 2.0 * p.bleed) and marks.get("opened") == p, "one cut through the local swelling")
			t.check(is_zero_approx(c.closed_loss(f, 0.2)), "the external surge replaces the internal drain")
			if t.check(await until(2 * HZ, func(): return not p.has_meta(&"deep_bruise")), "the surge is short"):
				t.check(is_equal_approx(sample_flow(p), p.bleed) and p.bleed <= 0.86, "no permanent rate increase")
	await Kit.close(self, m)


func test_the_stone_volley_shares_one_wound_and_one_impulse_budget() -> void:
	var m := await duel()
	await lane(m, 1.5, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bruise_bleed, "burst", f.torso.global_position)
	if receipt(c, "bruise_bleed", "burst"):
		var marks: Dictionary = c.told
		t.eq(c.thrown.size(), 3, "three individually swept rocks")
		if t.check(await until(HZ / 2, func(): return marks.has("swelling")), "at least one part reached"):
			await Kit.steps(self, 12)
			var part_ids := {}
			var sum := 0.0
			for row: Dictionary in c.marks.values():
				part_ids[row.p] = true
				sum += float(row.k)
			t.check(c.marks.size() == part_ids.size() and part_ids.size() <= 3, "no limb hit twice")
			t.check(sum <= 1.001 and c.left_for(f) >= 0.0 and c.closed_loss(f, 1.0) <= Tuning.f("combo.bruise_bleed.dps") + 0.001, "three stones share one body cap")
			c.retire()
			t.check(not f.has_meta(&"bruise_cast") and part_ids.keys().all(func(p): return not p.has_meta(&"deep_bruise")), "eviction releases all marks")
	await Kit.close(self, m)


func test_physical_stone_bays_break_without_bruising_a_distant_hand() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.bruise_bleed, "wall", foot_of(f) - Vector3.RIGHT * 3.3)
	if receipt(c, "bruise_bleed", "wall"):
		await Kit.steps(self, HZ)
		if t.check(is_instance_valid(c) and c.posts.size() >= 3, "room to build bays"):
			var bay: Dictionary = c.posts[c.posts.size() >> 1]
			var at: Vector3 = bay.at + UP * 0.86
			var dir: Vector3 = c.flat_aim()
			t.check(is_instance_valid(bay.body) and not c.sees(at - dir, at + dir), "an actual closed bay")
			var p := stone_at(m, at, "arcane")
			if t.check(is_instance_valid(p), "the rival fired an ordinary arcane Bolt"):
				var marks: Dictionary = c.told
				if t.check(await until(HZ, func(): return marks.has("breach")), "an arcane impact opened a passage"):
					await Kit.steps(self, 3)
					t.check(c.sees(at - dir, at + dir) and not marks.has("swelling"), "a distant caster took no hand bruise")
	await Kit.close(self, m)
