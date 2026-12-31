extends Node
func _ready() -> void:
	for id: String in ["true_push","loose_room","even_step","even_step_art","tumble","tumble_art","carousel","momentum_mine","repelling_palm","wall_wrestler","weathering","weather_art","weather_age","springboard"]:
		var s: GDScript = load("res://scripts/duel/pairs/%s.gd" % id)
		print("PARSE %s %s" % ["ok " if s != null and s.can_instantiate() else "BAD", id])
	for id: String in ["test_pairs_even_step","test_pairs_tumble","test_pairs_carousel","test_pairs_momentum_mine","test_pairs_repelling_palm","test_pairs_wall_wrestler","test_pairs_weathering","test_pairs_springboard","film_wave1a","room_stuff"]:
		var s: GDScript = load("res://tests/%s.gd" % id)
		print("PARSE %s %s" % ["ok " if s != null and s.can_instantiate() else "BAD", id])
	get_tree().quit()
