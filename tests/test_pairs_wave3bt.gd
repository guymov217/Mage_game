extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BT.
const BATCH_BT := ["thunderclap", "fire_front", "water_hammer", "fogbank", "tremor", "ground_wave"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BT)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BT)
