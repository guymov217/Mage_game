extends "res://tests/pair_wave_kit.gd"
## Fire, water, earth and ice in shadow. First releases have no retry.
const BATCH_S := ["smolder", "lightless", "ink", "soot_wand", "dusk_stone", "murk"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_S)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_S)
