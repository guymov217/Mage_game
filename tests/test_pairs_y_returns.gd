extends "res://tests/life_reply_kit.gd"
## Cautery treats its owner in test_pairs_cautery. The other five
## sleeves deliver an actual return stroke to the attacking creature.


func test_regrowth_leaves_ash_on_a_real_reply() -> void:
	await life_reply("regrowth", "ash")


func test_cleansing_washes_the_biter() -> void:
	await life_reply("cleansing", "soaked")


func test_healing_spring_hits_the_biter() -> void:
	await life_reply("healing_spring", "soaked")


func test_ball_chain_returns_a_husk() -> void:
	await life_reply("ball_chain", "husk")


func test_root_wedge_leaves_a_seed_after_contact() -> void:
	await life_reply("root_wedge", "seeded")
