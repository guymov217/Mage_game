extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, BL.
const BATCH_BL := ["white_leash", "locked_fold", "quickling", "mockingbird", "rider", "stargrains"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_BL)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_BL)
