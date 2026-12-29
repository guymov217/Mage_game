extends "res://tests/pair_wave_kit.gd"
## First releases have no retry.
const BATCH_AQ := ["balloon", "pinweight", "wrench", "wand_scale", "scale_vertigo", "sundial"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AQ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AQ)


func test_size_ring_on_the_speed_jump_and_a_plain_air_spiral() -> void:
	var m := await _pair_match("sundial")
	await lane(m, 6.0)
	for ring in [true, false]:
		var symbols: Array = BOOK["sundial"] if ring else ["crescent", "spiral"]
		var form := "nova" if ring else "burst"
		var pen := StrokeSynth.new(36)
		var path := pen.draw({"symbols": symbols, "ending": form, "size": 0.25, "noise": 0.4,
			"speed": 1.36, "comma_s": 0.55, "events": true, "hz": HZ,
			"screen": get_viewport().get_visible_rect().size})
		var ci := m.court.caster
		var old: CastEvent = m.casters[0].last_event
		await draw(m.court, path, ci.wand_hand())
		if ci.charged():
			await Kit.steps(self, 6)
			await tap(m.court, ci.wand_hand())
		var ev: CastEvent = m.casters[0].last_event
		var want := "size" if ring else "air"
		t.check(ev != null and ev != old and ev.spec != null and ev.stroke != null
			and ev.spec.subject == "shadow" and ev.spec.payload == want and ev.spec.form == form
			and ev.mana_before > ev.mana_after, "read the paid " + want + " " + form + " correctly")
		await Kit.steps(self, HZ)
	await Kit.close(self, m)
