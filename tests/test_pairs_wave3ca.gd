extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CA.
const BATCH_CA := ["rain_hedge", "seed_ice", "cinder_chair", "gargoyle", "singing_shard", "beacon"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CA)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CA)
