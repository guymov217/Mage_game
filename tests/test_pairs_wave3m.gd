extends "res://tests/pair_wave_kit.gd"
## Six ways to lift a body or its cover. First releases have no retry.
const BATCH_M := ["sky_lantern", "lantern", "floating_screen", "water_globe", "raft", "deadweight"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_M)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_M)
