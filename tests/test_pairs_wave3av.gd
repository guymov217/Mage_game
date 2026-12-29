extends "res://tests/av_stock_kit.gd"
## Alchemy, Nature, animated props and a moving eclipse. First releases have no retry.
const BATCH_AV := ["springstep", "hare_snare", "heartwood", "giant_prop", "marching_prop", "blind_moon"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AV)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AV)
