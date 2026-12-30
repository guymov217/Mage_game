extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CZ.
const BATCH_CZ := ["wound_spark", "crimson_chain", "thorn_crown", "blood_thread", "wound_briar", "red_hedge"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CZ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CZ)
