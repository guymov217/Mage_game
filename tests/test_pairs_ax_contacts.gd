extends "res://tests/shade_receipt_kit.gd"


func test_shadow_hands_declined() -> void:
	await _shadow_duel("shadow_hands",true)


func test_shadow_hands_earned() -> void:
	await _shadow_duel("shadow_hands",false)


func test_shadow_hands_changed_side() -> void:
	await _shadow_story("shadow_hands",true)


func test_shadow_hands_same_receiver() -> void:
	await _shadow_story("shadow_hands",false)


func test_dark_bleed_declined() -> void:
	await _shadow_duel("dark_bleed",true)


func test_dark_bleed_earned() -> void:
	await _shadow_duel("dark_bleed",false)


func test_dark_bleed_changed_side() -> void:
	await _shadow_story("dark_bleed",true)


func test_dark_bleed_same_receiver() -> void:
	await _shadow_story("dark_bleed",false)


func test_dusk_moss_declined() -> void:
	await _shadow_duel("dusk_moss",true)


func test_dusk_moss_earned() -> void:
	await _shadow_duel("dusk_moss",false)


func test_dusk_moss_changed_side() -> void:
	await _shadow_story("dusk_moss",true)


func test_dusk_moss_same_receiver() -> void:
	await _shadow_story("dusk_moss",false)
