extends "res://tests/pair_wave_kit.gd"
## Wave 1G includes five blade payloads and both directions of the thaw.
const EDGES := ["cinder", "jetcut", "flint", "shear", "glass_cut", "thaw_splash", "thaw_runoff"]


func test_each_combination_launches_on_imperfect_first_attempts() -> void:
	await noisy_bolts(EDGES)


func test_thaws_and_blades_keep_distinct_silhouettes() -> void:
	await distinct_walls(EDGES)
