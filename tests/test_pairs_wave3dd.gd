extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, DD.
const BATCH_DD := ["force_press", "blood_sigil", "force_brace", "life_seal", "snap_well", "drive_down"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_DD)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_DD)
