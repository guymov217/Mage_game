extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, AX.
const BATCH_AX := ["wraith", "shadow_hands", "night_vine", "dusk_moss", "dark_bleed", "red_shutter"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AX.slice(0, -1))


func test_first_red_shutter_release() -> void:
	t.eq(BATCH_AX[-1], "red_shutter", "shutter is the last order")
	await noisy_bolts([BATCH_AX[-1]])


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AX)
