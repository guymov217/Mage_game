extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BD.
const BATCH_BD := ["hand_puppet", "gaze_puppet", "overgrowth", "burial", "bone_splinter", "ghoul"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BD)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BD)
