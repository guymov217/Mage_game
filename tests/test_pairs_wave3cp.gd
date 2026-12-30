extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CP.
const BATCH_CP := ["limp_fall", "ring_arc", "iron_exit", "plate_pass", "briar_cradle", "pantry_thorns"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CP)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CP)
