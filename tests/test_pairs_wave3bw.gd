extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BW.
const BATCH_BW := ["die_rubble", "solid_cast", "painted_hand", "hem_draw", "wind_draw", "backdraft_lots"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BW)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BW)
