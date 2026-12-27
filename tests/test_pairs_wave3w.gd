extends "res://tests/pair_wave_kit.gd"
## Light and matter. First releases have no retry.
const BATCH_W := ["flare", "rainbow", "heat_mirage", "scrapwind", "sunstone", "spall"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_W)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_W)
