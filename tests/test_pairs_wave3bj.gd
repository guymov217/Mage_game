extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BJ.
const BATCH_BJ := ["mole", "stone_box", "ice_egg", "skater", "falcon", "retriever"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BJ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BJ)
