extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BZ.
const BATCH_BZ := ["twin_halves", "lost_blade", "junk_heap", "steered_prop", "barrel_skid", "puddle_drinker"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BZ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BZ)
