extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CN.
const BATCH_CN := ["sender_mine", "lift_carry", "swapped_eyes", "gaze_tunnel", "blood_return", "wound_siphon"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CN)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CN)
