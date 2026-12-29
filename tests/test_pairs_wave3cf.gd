extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CF.
const BATCH_CF := ["crooked_tell", "painted_draw", "borrowed_coat", "still_life", "paper_kite", "lane_spinner"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CF)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CF)
