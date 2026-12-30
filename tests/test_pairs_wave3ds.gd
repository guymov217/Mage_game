extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and wall silhouettes, DS.
const BATCH_DS := ["chime_lane", "bell_shirt", "dance", "prop_blast", "tone_lot", "last_crash"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DS)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DS)
