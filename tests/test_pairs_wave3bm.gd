extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BM.
const BATCH_BM := ["paper_jelly", "juggler", "tamer", "panic_bite", "scaled_awake", "fish"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BM)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BM)
