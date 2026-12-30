extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DB.
const BATCH_DB := ["ion_channel", "arc_eye", "compass", "mirror_slug", "phototropism", "sunstrip"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DB)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DB)
