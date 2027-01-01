extends Node
func _ready() -> void:
	for p in ["res://scripts/ordan/maps/frozen_lake.gd", "res://scripts/ordan/maps/lake_ice.gd", "res://scripts/ordan/maps/things/ice_block_view.gd", "res://scripts/ordan/maps/things/ice_block.gd", "res://tests/ice_block_kit.gd", "res://tests/test_thing_ice_block.gd", "res://tests/test_thing_ice_block_many.gd", "res://tests/film_ice_block.gd"]:
		var s = load(p)
		print("CHECK ", p, " ", s != null and s.can_instantiate())
	get_tree().quit()
