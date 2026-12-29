extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, AZ.
const BATCH_AZ := ["mirror_puff", "mute", "cloud_pipe", "shade_step", "fog_troupe", "doppelganger"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AZ)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AZ)
