extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BB.
const BATCH_BB := ["nightshade", "bramble_hide", "cloth_wake", "prop_shadow", "dusk_hound", "smoke_foldling"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BB)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BB)
