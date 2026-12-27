extends "res://tests/pair_attacker_kit.gd"


func test_both_orders_answer_the_creature_that_hit_the_coat() -> void:
	for id: String in ["frozen_dead", "caltrops", "slingbone", "wall_wrestler", "bone_carrier", "dead_cut"]:
		await coat_reply(id)


func test_an_empty_hurl_and_an_unowned_cut_cannot_pick_a_bystander() -> void:
	await coat_reply("slingbone", "gone")
	await coat_reply("bone_carrier", "anonymous")
	await coat_reply("dead_cut", "anonymous")
