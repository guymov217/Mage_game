extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CO.
const BATCH_CO := ["hollow_cover", "material_swap", "furniture_door", "freight_gate", "overhead_slam", "implosion"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CO)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CO)
