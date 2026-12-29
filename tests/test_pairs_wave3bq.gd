extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BQ.
const BATCH_BQ := ["heat_double", "false_fire", "false_floor", "mirror_spring", "frost_mirage", "false_frost"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BQ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BQ)
