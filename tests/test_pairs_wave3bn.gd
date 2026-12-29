extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BN.
const BATCH_BN := ["vine_tail", "mender", "blood_hound", "mosquito", "bat", "howler"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BN)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BN)
