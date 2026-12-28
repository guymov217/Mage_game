extends "res://tests/pair_wave_kit.gd"
## Six ordered interactions. First releases have no retry.
const BATCH_AK := ["sail_gate", "flank_draught", "frozen_gate", "kneecap", "cover_pass", "rear_edge"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AK)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AK)
