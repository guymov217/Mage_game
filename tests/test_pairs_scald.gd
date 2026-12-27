extends "res://tests/boil_kit.gd"
const BATCH := ["scald"]


func test_scald_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.scald), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], "blood+fire")
	await forms_on_a_man(BATCH)


func test_scald_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await blood_beast("scald")


func test_scald_rival_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await boil_ward("scald")


func test_scald_first_attempts() -> void:
	await noisy_bolts(BATCH)


func test_scald_bot_conditions() -> void:
	await boil_choice("blood+fire")


func test_scald_pays_cuts_thaws_then_hurts_across_the_patch_during_a_roll() -> void:
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.scald, "bolt", f.torso.global_position)
	if boil_paid(c, "scald", "bolt"):
		t.check(not c.thrown.is_empty() and is_equal_approx(c.thrown[0].mass_kg, float(Grammar.element("blood").mass)), "real blood mass")
		var marks: Dictionary = c.told
		f.torso.frozen_until = VoxelPart.clock() + 2.0
		Fire.add_spot(f.torso, "frost", 2.0, f.torso.global_position)
		if t.check(await until(HZ, func(): return marks.has("scalded")), "a paid dart leaves a wet patch"):
			var patch: Dictionary = c.patches[0]
			t.check(patch.parts.size() > 1 and patch.parts.size() <= int(c.cfg.spread_n), "a shallow film across nearby body parts")
			t.check(marks.has("unlocked") and f.torso.frozen_until <= VoxelPart.clock() and not f.torso.spots.any(func(s): return s.kind == "frost"), "heat melts the ice at contact")
			t.check(not ClothLayer.on_fire(f), "no ignition on robe or skin")
			f.fall(0.86, true)
			var before := float(patch.amount)
			var skin := 0.0
			for part: VoxelPart in patch.parts:
				skin += part.hp
			await Kit.steps(self, roundi(HZ * 0.62))
			if t.check(is_instance_valid(c), "the rolling body still carries the hot film"):
				t.check(c.patches.size() == 1 and float(patch.amount) > before and not ClothLayer.on_fire(f), "a roll cannot end a scald like a flame")
				var later := 0.0
				for part: VoxelPart in patch.parts:
					later += part.hp
				t.check(later < skin, "the wet skin itself loses health")
				t.check(float(c._given[f.get_instance_id()]) <= c.budget, "single bodily impact cap")
				await Kit.steps(self, HZ)
				t.check(marks.has("finished") and not marks.has("cooled"), "actual cling expires naturally")
	await Kit.close(self, m)


func test_scald_water_ends_a_hot_patch_immediately() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.scald, "bolt", f.torso.global_position)
	if boil_paid(c, "scald", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("simmer")), "heat began to work"):
			var patch: Dictionary = c.patches[0]
			var before := float(patch.amount)
			pairs_of(m).touch("water", "bolt", patch.first.global_position)
			t.check(c.patches.is_empty() and marks.has("cooled"), "the actual patch washed away")
			await Kit.steps(self, HZ / 2)
			t.check(is_equal_approx(before, float(patch.amount)) and not ClothLayer.on_fire(f), "no heat damage after cooling")
	await Kit.close(self, m)


func test_scald_life_must_reach_the_correct_arm_to_starve_a_dart() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.scald, "bolt", f.torso.global_position)
	if boil_paid(c, "scald", "bolt") and t.check(not c.thrown.is_empty(), "a real dart in flight"):
		var fore: VoxelPart = c.casting_arm()
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("life", "bolt", f.torso.global_position)
		t.check(p.in_flight() and c.ev.open_cut > 0.0, "remote life cannot steal the price")
		pairs_of(m).touch("life", "bolt", fore.global_position)
		t.check(marks.has("sealed") and marks.has("starved") and c.ev.open_cut == 0.0 and not p.in_flight(), "an actual closure on the casting arm ends the travelling blood")
		await Kit.steps(self, HZ)
		t.check(not marks.has("scalded") and not marks.has("paid_off"), "no delayed impact from the cancelled dart")
	await Kit.close(self, m)


func test_scald_beam_keeps_its_normal_blood_drain_and_one_heat_budget() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.scald, "beam", f.torso.global_position)
	if boil_paid(c, "scald", "beam"):
		var pool: ManaPool = m.casters[0].pool
		var old := pool.blood_debt_total
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("scalded")), "heated beam touched a body"):
			var q: Dictionary = c.patches[0]
			var end := float(q.end)
			await Kit.steps(self, HZ / 3)
			t.check(pool.blood_debt_total > old, "a held beam keeps charging the real forearm")
			t.check(c.patches.size() == 1 and is_equal_approx(c.patches[0].end, end), "no reset from a second sweep")
			t.check(not ClothLayer.on_fire(f), "the jet is boiling liquid throughout")
			pairs_of(m).touch("life", "bolt", c.casting_arm().global_position)
			var stopped := pool.blood_debt_total
			await Kit.steps(self, 12)
			t.check(marks.has("starved") and not m.casters[0].beam_held() and is_equal_approx(stopped, pool.blood_debt_total), "a sealed channel cannot still bill a held hand")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_scald_imbue_thaws_self_and_burns_only_the_near_attacker() -> void:
	var m := await lab_match(BOOK.scald, {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK.scald, "imbue", f.torso.global_position, 0.16)
	if boil_paid(c, "scald", "imbue"):
		var shin: VoxelPart = me.by_name.shinL
		shin.frozen_until = VoxelPart.clock() + 1.0
		t.check(await until(HZ / 3, func(): return c.told.has("unlocked") and shin.frozen_until <= VoxelPart.clock()), "the paid hot coat thaws a new freeze")
		boil_blow(m)
		await Kit.steps(self, 7)
		t.check(c.told.has("shed") and c.struck.is_empty(), "a remote shooter is out of reach")
		f.teleport(foot_of(me) + Vector3.RIGHT * 1.37, true)
		await Kit.steps(self, 9)
		boil_blow(m)
		t.check(await until(23, func(): return c.told.has("scalded")), "the nearby attacker takes the splash")
		t.check(c.struck.has(f.get_instance_id()) and not c.struck.has(me.get_instance_id()) and not ClothLayer.on_fire(f), "no self scald or flame")
	await Kit.close(self, m)


func test_hot_coat_reacts_to_the_actual_director_strike() -> void:
	await boil_director_contact("scald")
