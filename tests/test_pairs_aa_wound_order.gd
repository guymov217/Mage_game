extends "res://tests/red_gust_kit.gd"
## A paid Rime Hoop owns the stump while a real rival sends a Blood payload.
## The second hand launches before detachment so it tests a live cap throughout.


func test_crosswind_chooses_the_newer_frozen_cut_over_a_healed_scar() -> void:
	await _cap_and_contact("scab_wind")


func test_stitch_under_both_ice_seals_survives_both_releases() -> void:
	await _cap_and_contact("chilblain")


func _cap_and_contact(id: String) -> void:
	# Both hands need the lab endings and a paid pair slot. By default
	# the practice opponent only has ordinary releases.
	var m := await lab_match(BOOK.rime_hoop, {"foe":"still", "pairs_both_seats":true})
	await lane(m, 8.05, 5.0)
	var me := m.wizard(0).f
	var coat := await cast_pair(m, BOOK.rime_hoop, "imbue", me.torso.global_position, 0.16)
	if t.check(_story_receipt(coat, "rime_hoop", "imbue"), "Rime Hoop paid from the first hand"):
		var care: Dictionary = coat.told
		var rival := await rival_casts(m, BOOK[id])
		var ev: CastEvent = m.casters[1].last_event
		var got := "no release"
		if ev != null and ev.spec != null:
			got = "%s+%s/%s" % [ev.spec.subject,ev.spec.payload,ev.spec.form]
		if is_instance_valid(rival):
			got += " active %s+%s/%s cost %f/%f" % [rival.spec.subject, rival.spec.payload, rival.spec.form, rival.ev.mana_before, rival.ev.mana_after]
		if t.check(_story_receipt(rival, id, "bolt") and rival.source == m.wizard(1).f and rival.ev == ev,
				id + " from the second hand, got " + got):
			var marks: Dictionary = rival.told
			var old: VoxelPart = me.by_name.shinL
			seal_side(old, Vector3.RIGHT)
			var gone: VoxelPart = me.arm.L.fore
			var stump: VoxelPart = gone.parent_part
			me.detach_limb(gone, {"removed": [], "severed": []})
			var local := (stump.global_basis.inverse() * Vector3.RIGHT).normalized()
			stump.bleed = 1.54
			stump.open_wound(local * stump.half_ext, local, false, 0.0, 1.54)
			var rank := int(stump.get_meta(&"life_cut_order", 0))
			var scar: Dictionary = stump.get_meta(&"wind_cut", {})
			t.check(gone.severed and stump.stump and int(scar.get("rank", -1)) == rank and rank > int(old.get_meta(&"life_cut_order", 0)), "the new scab and Spring Breeze agree on cut order")
			if t.check(await until(HZ, func(): return care.has("sealed")), "the coat capped the attached stump"):
				t.check(care.sealed == stump and stump.has_meta(&"rime_stump") and not marks.has("paid_off"), "the cap preceded the rival's impact")
				t.check(is_zero_approx(stump.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0)), "the cap pauses active and passive loss")
				if id == "scab_wind":
					if t.check(await until(HZ, func(): return marks.has("peeled")), "Air finds a real windward seal"):
						t.check(marks.peeled == stump and is_zero_approx(old.bleed) and not stump.has_meta(&"rime_stump"), "only the latest facing wound reopens")
						t.check(stump.bleed > 0.0 and is_zero_approx(stump.artery) and float(marks.flow) <= 1.54, "the cap becomes a bounded ordinary cut")
						t.check(Care.close(stump) and is_zero_approx(stump.bleed), "the reopened cut can be treated")
				else:
					if t.check(await until(HZ, func(): return marks.has("sealed")), "Chilblain reached the wearer"):
						t.check(stump.has_meta(&"rime_stump") and stump.has_meta(&"chilblain_hold"), "two distinct seals now guard the same wound")
						t.check(Care.close(stump), "an actual stitch closes both flow and the stump under the cap")
						await Kit.steps(self, 4 * HZ)
						t.check(gone.severed and stump.stump_t >= 12.0 and not stump.has_meta(&"rime_stump") and not stump.has_meta(&"chilblain_hold"), "the cast owners let go and no limb grew back")
						t.check(is_zero_approx(stump.bleed + stump.artery) and is_zero_approx(stump.bleed_step(0.0, 0.0, 0.0, 0.0, 0.0)), "neither thaw restores a closed wound")
	await Kit.close(self, m)
