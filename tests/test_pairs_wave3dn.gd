extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DN.
const BATCH_DN := ["rebel_plate", "iron_guard", "scrap_lots", "pilgrim_iron", "tidal_joint", "falling_star"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DN)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DN)
