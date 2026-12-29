extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CE.
const BATCH_CE := ["own_replay", "silent_clap", "may_floor", "late_briar", "pyrite_floor", "fool_plate"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CE)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CE)
