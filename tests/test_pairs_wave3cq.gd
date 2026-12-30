extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CQ.
const BATCH_CQ := ["vine_pass", "rim_vine", "stride_fold", "ear_boom", "through_the_hat", "lucky_exit"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CQ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CQ)
