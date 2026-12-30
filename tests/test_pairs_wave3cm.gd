extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CM.
const BATCH_CM := ["clockwork_swing", "second_charge", "amber_wave", "wall_return", "spotlight_exit", "light_pipe"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CM)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CM)
