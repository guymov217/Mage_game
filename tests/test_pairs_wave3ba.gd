extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BA.
const BATCH_BA := ["twilight_lottery", "dusk_draw", "blackout", "dark_adapt", "charcoal_print", "charcoal_dust"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BA)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BA)
