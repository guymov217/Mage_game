extends "res://tests/pair_wave_kit.gd"
## Air, ice and telekinesis with Levitation in each order. First releases have no retry.
const BATCH_N := ["tumble", "clean_air", "frost_weld", "ice_step", "ceiling_press", "catcher"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_N)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_N)
