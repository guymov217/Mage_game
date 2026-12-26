extends "res://tests/pair_wave_kit.gd"
## The second batch from Wave 2 includes two real Blood payments.
const BATCH_I := ["redwater", "drizzle", "clot", "sunmote", "blind_spot", "ossuary", "open_grave"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_I)


func test_walls_differ_in_silhouette_at_twelve_metres() -> void:
	await distinct_walls(BATCH_I)


func test_life_closes_only_the_remaining_casting_cut() -> void:
	for id: String in ["clot", "redwater"]:
		var m := await duel()
		await lane(m, 6.0)
		var ci := m.court.caster
		var arm: VoxelPart = m.wizard(0).f.arm[CastBody.side_of(ci.wand_hand())].fore
		arm.bleed = 1.4
		var c := await cast_pair(m, BOOK[id], "beam", m.wizard(1).f.torso.global_position)
		if t.check(is_instance_valid(c), "paid beam " + id):
			var ev: CastEvent = c.ev
			var pool: ManaPool = m.casters[0].pool
			var debt := pool.blood_debt_total
			await Kit.steps(self, HZ / 10)
			t.check(ev.open_cut > ev.wound_bleed and pool.blood_debt_total > debt, "deepens the same wound " + id)
			var due := ev.open_cut
			var paid := pool.blood_debt_total
			arm.bleed += 0.13
			var unrelated := arm.bleed - due
			t.check(unrelated > 0.13, "an earlier wound remains " + id)
			pairs_of(m).touch("life", "", arm.global_position)
			t.check(is_zero_approx(ev.open_cut) and is_equal_approx(arm.bleed, unrelated), "Life leaves other bleeding alone " + id)
			t.check(is_equal_approx(paid, pool.blood_debt_total), "no refund " + id)
			ci.unpress(ci.wand_hand())
			await Kit.steps(self, 3)
			t.check(is_equal_approx(paid, pool.blood_debt_total), "release stops the price " + id)
		await Kit.close(self, m)
