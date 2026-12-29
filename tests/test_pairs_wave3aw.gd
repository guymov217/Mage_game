extends "res://tests/pair_wave_kit.gd"
## Shadow, charged mist and iron. First releases have no retry.
const BATCH_AW := ["smoke_lid", "whisper_back", "cloud_spark", "ion_thread", "iron_soot", "iron_mark"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AW)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AW)
