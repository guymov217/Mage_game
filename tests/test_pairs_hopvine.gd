extends "res://tests/aperture_kit.gd"
const ID := "hopvine"
const ORDER := "size+life"


func test_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], "all eight endings")
	await forms_on_a_man([ID])


func test_moving_creature() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_seats_ward_and_moving_target() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)
	await moving_aperture(ID, ORDER)


func test_choices_and_friend() -> void:
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_hedge_at_twelve_metres() -> void:
	await distinct_walls([ID, "waxing", "grove"])
