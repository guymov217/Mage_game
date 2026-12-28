extends "res://tests/pair_wave_kit.gd"
## Size, bones, thunder and light. First releases have no retry.
const BATCH_AP := ["bone_porter", "behemoth", "waxing", "felled_tree", "spark_fork", "hanging_lens"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AP)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AP)
