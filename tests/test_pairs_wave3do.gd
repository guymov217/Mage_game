extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DO.
const BATCH_DO := ["glance", "silvering", "light_puppet", "lamp_guard", "spectrum_lot", "white_blink"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DO)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DO)
