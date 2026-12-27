extends "res://tests/pair_wave_kit.gd"
## Two orders for each of fire, air and ice with Blood. First releases have no retry.
const BATCH_AA := ["blood_plume", "scald", "scab_wind", "red_mist", "chilblain", "red_crust"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AA)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AA)
