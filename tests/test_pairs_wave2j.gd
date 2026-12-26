extends "res://tests/pair_wave_kit.gd"
## The last six of Wave 2. First releases have no retry.
const BATCH_J := ["freefall", "snatch", "shell_game", "firewood", "keystone", "reprise"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_J)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_J)
