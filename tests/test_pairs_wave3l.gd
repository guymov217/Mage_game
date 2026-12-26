extends "res://tests/pair_wave_kit.gd"
## The other seven orders around Lightning. First releases have no retry.
const BATCH_L := ["scatter", "insulator", "shiver", "sting", "sling", "arc_gap", "fernmark"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_L)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_L)
