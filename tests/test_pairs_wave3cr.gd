extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CR.
const BATCH_CR := ["gullet", "blink_beast", "adrift", "momentum_mine", "mooring", "seeking_pod"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CR)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CR)
