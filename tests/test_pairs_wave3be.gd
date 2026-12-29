extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BE.
const BATCH_BE := ["gravepost", "ivory_frame", "tracker", "rewind", "walking_well", "bone_hail"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BE)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BE)
