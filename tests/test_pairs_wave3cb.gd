extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CB.
const BATCH_CB := ["blood_gift", "false_gate", "glass_double", "perfect_quartet", "dust_drop", "false_wells"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CB)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CB)
