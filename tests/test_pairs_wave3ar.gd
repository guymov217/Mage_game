extends "res://tests/pair_wave_kit.gd"
## First releases have no retry.
const BATCH_AR := ["dusk_spire", "ar_cushion", "hopvine", "ar_seam", "red_lens", "ar_bigfoot"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AR)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AR)
