extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CS.
const BATCH_CS := ["sprite", "static_drift", "iron_lift", "keel", "treetop", "wind_burr"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CS)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CS)
