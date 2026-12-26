extends "res://tests/pair_wave_kit.gd"
## Six orders around lightning. First releases have no retry.
const BATCH_K := ["fire_shock", "shock_fire", "ground_stake", "fulgurite", "charged", "tempest"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_K)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_K)
