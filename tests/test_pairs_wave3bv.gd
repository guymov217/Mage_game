extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BV.
const BATCH_BV := ["prism_fire", "fuel_roll", "prism_core", "frost_draw", "tide_dice", "pool_reading"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BV)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BV)
