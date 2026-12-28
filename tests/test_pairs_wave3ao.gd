extends "res://tests/pair_wave_kit.gd"
## Six ordered interactions. First releases have no retry.
const BATCH_AO := ["crate_wake", "broad_front", "rime_puck", "palm_press", "giant_palm", "tailoring"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AO)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AO)
