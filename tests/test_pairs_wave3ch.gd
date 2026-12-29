extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CH.
const BATCH_CH := ["vine_leash", "iron_briar", "bronze_gong", "ringing_iron", "reed_drum", "waking_wood"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CH)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CH)
