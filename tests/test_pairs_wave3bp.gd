extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BP.
const BATCH_BP := ["pop_up", "herder", "wild_deck", "paper_menagerie", "fate", "undertow_gate"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BP)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BP)
