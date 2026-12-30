extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DL.
const BATCH_DL := ["pull_chain", "tall_strike", "gold_trail", "gold_press", "live_conductor", "spark_skip"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DL)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DL)
