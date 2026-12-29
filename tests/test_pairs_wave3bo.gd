extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BO.
const BATCH_BO := ["shuffle_pack", "flanker", "thorn_ball", "root_lurker", "moths", "firefly"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BO)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BO)
