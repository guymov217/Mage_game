extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CG.
const BATCH_CG := ["gilt_arc", "iron_rod", "sap_burst", "copper_roots", "charged_sleeves", "rolling_boom"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CG)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CG)
