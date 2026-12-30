extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CK.
const BATCH_CK := ["backpull", "second_seal", "stale_light", "amber_print", "double_strike", "arc_cage"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CK)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CK)
