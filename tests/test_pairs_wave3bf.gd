extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BF.
const BATCH_BF := ["calcify", "boneyard", "borrowed_robe", "false_muster", "clatter", "rattle"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BF)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BF)
