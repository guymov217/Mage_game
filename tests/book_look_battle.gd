extends "res://tests/favourites_sketch.gd"
## The duel of the sketch with the book of the new look in his hand.   -- --probe book_look_battle battle | strip      ARENA, SHOT_DIR
const Worn := preload("res://tests/book_look_hand.gd")


func _carried() -> Held:
	return Worn.new()
