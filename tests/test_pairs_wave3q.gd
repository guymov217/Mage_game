extends "res://tests/pair_wave_kit.gd"
## Six ways to alter perception and movement. First releases have no retry.
const BATCH_Q := ["panic", "hat_wick", "looking_glass", "tear_blur", "starfall", "concussion"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_Q)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_Q)
