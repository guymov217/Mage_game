extends "res://tests/pair_wave_kit.gd"
## Blood, blades, hands and two marked wounds. First releases have no retry.
const BATCH_AB := ["blood_bank", "wring", "ripsaw", "crimson", "blood_scent", "bruise_bleed"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_AB)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_AB)
