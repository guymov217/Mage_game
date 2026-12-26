extends "res://tests/pair_wave_kit.gd"
## Each pair ends with the same hand gesture. Make the source of the grab count.
const HANDS := ["fire_grasp", "undertow", "ricochet_volley", "whiplash", "rivet", "hook"]


func test_the_grabs_follow_imperfect_first_attempts() -> void:
	await noisy_bolts(HANDS)


func test_the_grabs_have_distinct_walls_at_twelve_metres() -> void:
	await distinct_walls(HANDS)
