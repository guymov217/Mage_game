extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BX.
const BATCH_BX := ["seam_roots", "root_jack", "graft", "root_gate", "thistledown", "springpost"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BX)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BX)
