extends "res://tests/pair_wave_kit.gd"
## Shadow and wind, telekinesis and blades. First releases have no retry.
const BATCH_T := ["rolling_smoke", "snuffer", "hood_down", "shadow_stake", "blind_hem", "dark_slit"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_T)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_T)
