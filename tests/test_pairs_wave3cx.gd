extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CX.
const BATCH_CX := ["wake_vine", "triage_arc", "magnet_root", "bone_pin", "drag_root", "bark_splint"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CX)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CX)
