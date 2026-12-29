extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BK.
const BATCH_BK := ["cloth_beast", "mantis", "static_fur", "feral_shock", "iron_mite", "iron_beetle"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BK)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BK)
