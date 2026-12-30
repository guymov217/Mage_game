extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CT.
const BATCH_CT := ["nerve_tic", "startled_release", "shell_shock", "iron_mind", "lotus", "gaze_vine"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CT)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CT)
