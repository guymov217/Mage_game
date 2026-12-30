extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and wall silhouettes, DR.
const BATCH_DR := ["evil_eye", "unwatched", "mind_lot", "view_lot", "double_beat", "fault_bell"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DR)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DR)
