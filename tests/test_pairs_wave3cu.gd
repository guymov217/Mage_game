extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CU.
const BATCH_CU := ["ringing_gaze", "wrong_foot", "sky_mirror", "gaze_lift", "hanging_drum", "standing_wave"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CU)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CU)
