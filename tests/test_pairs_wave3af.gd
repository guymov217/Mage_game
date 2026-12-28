extends "res://tests/pair_wave_kit.gd"
## Eight more time interactions. First releases have no retry.
const BATCH_AF := ["keystone_return", "hanging_rubble", "weathering", "held_breath", "frost_seed", "supercool", "boomerang", "stone_hands"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AF)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AF)
