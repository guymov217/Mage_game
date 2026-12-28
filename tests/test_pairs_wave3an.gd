extends "res://tests/pair_wave_kit.gd"
## Six ordered interactions. First releases have no retry.
const BATCH_AN := ["steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AN)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AN)
