extends "res://tests/pair_wave_kit.gd"
## Life and air, ice and blades in both orders. First releases have no retry.
const BATCH_Z := ["spring_breeze", "fan_leaf", "frost_cocoon", "rime_hoop", "wound_root", "razorleaf"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_Z)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_Z)
