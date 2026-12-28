extends "res://tests/pair_wave_kit.gd"
## Time, blades, stone and heat. First releases have no retry.
const BATCH_AG := ["gilt_echo", "blade_clock", "cairn_heart", "low_ram", "furnace", "slag"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AG)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AG)
