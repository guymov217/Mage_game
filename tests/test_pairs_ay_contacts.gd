extends "res://tests/shade_receipt_kit.gd"


func test_dark_wand_declined() -> void:
	await _shadow_duel("dark_wand",true)


func test_dark_wand_earned() -> void:
	await _shadow_duel("dark_wand",false)


func test_dark_wand_changed_side() -> void:
	await _shadow_story("dark_wand",true)


func test_dark_wand_same_receiver() -> void:
	await _shadow_story("dark_wand",false)


func test_blind_ribbon_declined() -> void:
	await _shadow_duel("blind_ribbon",true)


func test_blind_ribbon_earned() -> void:
	await _shadow_duel("blind_ribbon",false)


func test_blind_ribbon_changed_side() -> void:
	await _shadow_story("blind_ribbon",true)


func test_blind_ribbon_same_receiver() -> void:
	await _shadow_story("blind_ribbon",false)
