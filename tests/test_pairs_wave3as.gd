extends "res://tests/pair_wave_kit.gd"
## Size, earth, arcane, time and gravity. First releases have no retry.
const BATCH_AS := ["battlement", "moraine", "inflate", "amber_hem", "echo_scale", "plummet_bulk"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AS)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AS)
