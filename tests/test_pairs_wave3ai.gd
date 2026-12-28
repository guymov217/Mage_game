extends "res://tests/pair_wave_kit.gd"
## Six ordered interactions. First releases have no retry.
const BATCH_AI := ["ice_bowl", "downspike", "trawl", "palm_pin", "crease", "guillotine"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AI)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AI)
