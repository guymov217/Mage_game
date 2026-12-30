extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CL.
const BATCH_CL := ["thorn_year", "growth_rings", "lodestone_hour", "stored_shove", "rust_chain", "rust_hour"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CL)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CL)
