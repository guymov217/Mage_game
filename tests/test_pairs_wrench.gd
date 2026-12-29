extends "res://tests/aperture_kit.gd"
const ID := "wrench"
const ORDER := "size+metal"


func test_wrench_eight_paid_contacts() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER)
	await forms_on_a_man([ID])


func test_wrench_eight_moving_trial_contacts() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_wrench_rival_bolt_and_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_wrench_coat_retaliates_only_against_the_sender() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_wrench_bot_reads_distance_motion_and_ward() -> void:
	await aperture_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_wrench_intercepts_a_moving_wizard() -> void:
	await moving_aperture(ID, ORDER)


func test_wrench_wall_at_twelve_metres() -> void:
	await distinct_walls(["waxing", "spark_fork", "iron_leash", ID])
