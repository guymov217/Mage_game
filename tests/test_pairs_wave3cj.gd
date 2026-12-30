extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CJ.
const BATCH_CJ := ["hanging_beat", "feather_clock", "red_rebate", "hanging_drops", "hindsight", "foresight"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CJ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CJ)
