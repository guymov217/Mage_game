extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BR.
const BATCH_BR := ["left_behind", "false_cover", "wind_chaff", "cross_gust", "fleeing_cut", "feint"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BR)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BR)
