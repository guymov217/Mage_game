extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CY.
const BATCH_CY := ["sunflower", "sunfed", "poppy", "calm", "listening_vine", "steady_hum"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CY)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CY)
