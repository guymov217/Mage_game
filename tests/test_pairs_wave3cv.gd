extends "res://tests/pair_wave_kit.gd"
## Paid first drawings and in-world wall silhouettes, CV.
const BATCH_CV := ["dry_arc", "even_current", "repelling_palm", "plate_borer", "helm_knock", "tuned_wave"]


func test_first_release_in_the_wide_book() -> void:
	await noisy_bolts(BATCH_CV)


func test_wall_outlines_at_twelve_metres() -> void:
	await distinct_walls(BATCH_CV)
