extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CI.
const BATCH_CI := ["recall", "slow_chute", "dilation", "late_crush", "second_spring", "green_hour"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CI)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CI)
