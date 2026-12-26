extends "res://tests/pair_wave_kit.gd"
## Two blade spins and five iron contacts. First releases have no retry.
const BATCH_O := ["pendulum", "spinning_top", "iron_slip", "drip_trail", "dent", "ore", "weld"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_O)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_O)
