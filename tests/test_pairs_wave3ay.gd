extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, AY.
const BATCH_AY := ["dark_wand", "blind_ribbon", "held_strike", "still_smoke", "heavy_smoke", "dark_well"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AY)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AY)
