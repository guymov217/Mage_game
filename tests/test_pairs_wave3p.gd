extends "res://tests/pair_wave_kit.gd"
## Iron, ice, hands and blades. First releases have no retry.
const BATCH_P := ["cold_short", "shackle", "iron_leash", "hammer_throw", "iron_edge", "disc_saw"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_P)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_P)
