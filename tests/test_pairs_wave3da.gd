extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DA.
const BATCH_DA := ["red_veil", "luminous_blood", "frenzy", "swoon", "heart_drum", "red_tide"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DA)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DA)
