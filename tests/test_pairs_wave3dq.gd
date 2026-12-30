extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DQ.
const BATCH_DQ := ["soil_lot", "running_lot", "heavy_head", "pink_ripple", "marble_gaze", "mercury_cuff"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DQ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DQ)
