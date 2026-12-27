extends "res://tests/pair_wave_kit.gd"
## Life and fire, water and earth, in both orders. First releases have no retry.
const BATCH_Y := ["cautery", "regrowth", "cleansing", "healing_spring", "ball_chain", "root_wedge"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_Y)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_Y)


## Same wound, lane, price path and skill. A burning grip trades an
## immediate stop for closing the enemy's artery. The reverse reserves
## a longer grip on the ground and leaves the artery open at impact.
func test_order_changes_who_benefits_from_a_wound() -> void:
	var spans := {}
	for id: String in ["cautery", "regrowth"]:
		var m := await duel()
		await lane(m, 5.3, 5.0)
		var rival := m.wizard(1).f
		rival.torso.artery = 1.0
		var c := await cast_pair(m, BOOK[id], "bolt", rival.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and c.ev.stroke != null
				and c.spec.form == "bolt" and c.spec.subject == GlyphBank.school_of(BOOK[id][0])
				and c.spec.payload == GlyphBank.school_of(BOOK[id][1]), "live paid " + id):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("paid_off")), "real contact"):
				var immediate := id == "cautery"
				t.eq(rival.torso.artery == 0.0, immediate, "only fire first seals the bleeding enemy")
				t.eq(not c.grips.is_empty(), immediate, "only fire first traps on contact")
				if not immediate and t.check(marks.has("ash"), "the seed is still exposed"):
					# Let the original shove finish. The enemy can cross back
					# onto the same soil just before it sprouts.
					await Kit.steps(self, roundi(Tuning.f("combo.life_fire.sprout_s") * HZ * 0.71))
					t.check(not marks.has("gripped") and not marks.has("sprouted"), "room to leave")
					rival.teleport(marks.ash, true)
					t.check(await until(HZ, func(): return marks.has("gripped")), "returning to the ash costs a longer hold")
				if t.check(not c.grips.is_empty(), "a live restraint"):
					spans[id] = c.grips[0].left
		await Kit.close(self, m)
	t.check(spans.size() == 2 and spans.regrowth > spans.cautery, "waiting earns a longer grip")
