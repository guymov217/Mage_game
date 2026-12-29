extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CD.
const BATCH_CD := ["poppet", "false_wounds", "delusion", "four_eyes", "afterglow_decoy", "last_flash"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CD)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CD)
