extends "res://tests/aperture_kit.gd"
const ID := "ar_cushion"
const ORDER := "life+size"


func test_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "all endings")
	await forms_on_a_man([ID])


func test_trial() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_reverse_seat_and_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_one_receipt() -> void:
	await windy_sleeve(ID)


func test_bot() -> void:
	await aperture_bot(ORDER)


func test_wall_projection() -> void:
	await distinct_walls([ID, "regrowth", "waxing"])
