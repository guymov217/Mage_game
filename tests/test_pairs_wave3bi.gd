extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BI.
const BATCH_BI := ["remote_raise", "pickpocket", "wyrm", "size_thief", "gull", "stoop"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BI)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BI)
