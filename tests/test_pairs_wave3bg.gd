extends "res://tests/av_stock_kit.gd"
## Paid first drawings and in-world wall silhouettes, BG.
const BATCH_BG := ["grave_pollen", "grave_jaw", "stare", "xray", "wielded", "usurp"]


func _bench_needed() -> bool:
	return _bench_wave_id == "usurp"


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BG)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BG)
