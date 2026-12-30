extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DP.
const BATCH_DP := ["knee_root", "timber_fall", "bark_boots", "living_pier", "rooted_guard", "hedge_charge"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DP)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DP)
