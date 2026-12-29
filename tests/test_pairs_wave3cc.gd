extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CC.
const BATCH_CC := ["rising_double", "hollow_steps", "late_double", "shuffled_return", "borrowed_scars", "living_tell"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CC)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CC)
