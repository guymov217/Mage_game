extends "res://tests/pair_wave_kit.gd"
## Blades around Arcane, fire and water around Time. First releases have no retry.
const BATCH_AE := ["pure_edge", "unlace", "rekindle", "kiln", "time_crown", "salt_crust"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AE)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AE)
