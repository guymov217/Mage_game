extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, AX.
const BATCH_AX := ["wraith", "shadow_hands", "night_vine", "dusk_moss", "dark_bleed", "red_shutter"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AX)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AX)
