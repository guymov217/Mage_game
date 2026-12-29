extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BY.
const BATCH_BY := ["edge_lottery", "whistling_draw", "thorn_cuff", "sawgrass", "cold_shackle", "glacier_heist"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BY)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BY)
