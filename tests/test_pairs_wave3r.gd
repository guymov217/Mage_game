extends "res://tests/pair_wave_kit.gd"
## Air, ice, hands and blades around Psychic. First releases have no retry.
const BATCH_R := ["vertigo", "winded", "mirror_rink", "stiff_neck", "coin_turn", "gaze_lock", "phantom_pain", "sight_edge"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_R)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_R)
