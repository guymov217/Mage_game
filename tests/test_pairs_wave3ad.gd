extends "res://tests/pair_wave_kit.gd"
## Force and stone, wind and hand. First releases have no retry.
const BATCH_AD := ["through_blow", "bound_boulder", "even_step", "jetstream", "force_cube", "pry"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AD)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AD)
