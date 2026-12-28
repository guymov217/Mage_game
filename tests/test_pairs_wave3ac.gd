extends "res://tests/pair_wave_kit.gd"
## Force and fire, water and ice in both orders. First releases have no retry.
const BATCH_AC := ["sealed_flame", "pressed_brand", "laminar", "washdown", "impale", "force_ice"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AC)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AC)
