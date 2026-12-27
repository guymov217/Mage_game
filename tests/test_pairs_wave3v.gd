extends "res://tests/pair_wave_kit.gd"
## Ice, telekinesis and blades around Necromancy. First releases have no retry.
const BATCH_V := ["frozen_dead", "caltrops", "slingbone", "wall_wrestler", "bone_carrier", "dead_cut"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_V)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_V)
