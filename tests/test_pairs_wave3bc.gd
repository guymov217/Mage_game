extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BC.
const BATCH_BC := ["grave_current", "galvanism", "air_skeleton", "hoist", "iron_hunter", "scavenger"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BC)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BC)
