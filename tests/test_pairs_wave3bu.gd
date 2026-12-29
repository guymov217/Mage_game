extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BU.
const BATCH_BU := ["thin_boom", "brace_break", "clapstones", "tremor_hand", "siren", "sawtooth"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BU)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BU)
