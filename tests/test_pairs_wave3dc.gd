extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DC.
const BATCH_DC := ["fixation", "open_eye", "sniper_shatter", "water_flash", "head_rush", "blood_bubble"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DC)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DC)
