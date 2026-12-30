extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CW.
const BATCH_CW := ["afterspot", "pinhole", "thought_jolt", "clear_mind", "root_cage", "burrow"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CW)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CW)
