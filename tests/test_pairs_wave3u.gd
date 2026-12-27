extends "res://tests/pair_wave_kit.gd"
## Fire, water and air around Necromancy. First releases have no retry.
const BATCH_U := ["pyre", "emberhold", "undertide", "keelbone", "backstop", "bellows"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_U)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_U)
