extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BS.
const BATCH_BS := ["false_weight", "phantom_volley", "false_current", "late_arc", "listing_shot", "hollow_wand"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BS)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BS)
