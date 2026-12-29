extends "res://tests/pair_wave_kit.gd"
## Gravity, sound, space and illusion with Size. First releases have no retry.
const BATCH_AT := ["drawing_well", "downbeat", "pitchglass", "warp_weft", "sleeve_gate", "lens_parade"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AT)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AT)
