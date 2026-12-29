extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BH.
const BATCH_BH := ["carrion", "deathmark", "lottery_bones", "grave_draw", "eel", "leapfrog"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BH)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BH)
