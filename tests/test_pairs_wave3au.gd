extends "res://tests/pair_wave_kit.gd"
## Illusion, Chaos, Light and Alchemy with Size. First releases have no retry.
const BATCH_AU := ["looming", "wild_draft", "prismatic_wager", "lopsided", "penlight", "rubber_carom"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AU)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AU)
