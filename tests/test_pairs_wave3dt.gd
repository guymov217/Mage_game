extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and wall silhouettes, DT.
const BATCH_DT := ["ash_newt", "hearth_hound", "firewild"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DT)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DT)
