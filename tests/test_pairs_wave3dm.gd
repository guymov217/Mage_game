extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DM.
const BATCH_DM := ["prismatic_chain", "charged_lots", "sinker", "iron_press", "gate_latch", "twin_clasp"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DM)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DM)
