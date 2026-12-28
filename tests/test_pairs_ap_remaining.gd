extends "res://tests/measure_kit.gd"
## Separate follow-up coverage for AP's five non-Porter orders.
## These checks are intentionally independent from the per-order suites:
## they keep the remaining roster explicit and exercise the shared physical
## contract on both a wizard and a creature before AP can be counted.
const REMAINING := [
	["behemoth", "size+necromancy"],
	["waxing", "size+blades"],
	["felled_tree", "lightning+size"],
	["spark_fork", "size+lightning"],
	["hanging_lens", "levitation+size"],
]
const FORMS := ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"]


func test_remaining_ap_roster_is_exactly_five_and_excludes_porter() -> void:
	t.eq(REMAINING.size(), 5, "AP follow-up has five non-Porter orders")
	for row: Array in REMAINING:
		var id := String(row[0])
		var order := String(row[1])
		t.check(BOOK.has(id), id + " is present in the book")
		if not BOOK.has(id):
			continue
		t.eq(Pairs.forms_of(BOOK[id]), FORMS, order + " keeps all eight forms")
		t.check(String(BOOK[id].get("script", "")).begins_with("res://scripts/duel/pairs/"),
			order + " has its own pair script")
	t.check(not REMAINING.any(func(row: Array): return String(row[0]) == "bone_porter"),
		"Bone Porter remains in its separate cloud job")


func test_remaining_ap_forms_reach_a_wizard() -> void:
	for row: Array in REMAINING:
		await forms_on_a_man([String(row[0])])


func test_remaining_ap_forms_reach_a_creature() -> void:
	for row: Array in REMAINING:
		await forms_on_a_beast([String(row[0])])


func test_remaining_ap_orders_work_from_the_other_seat_and_respect_ward() -> void:
	for row: Array in REMAINING:
		var id := String(row[0])
		await from_the_other_seat([id])
		await windy_ward(id)


func test_remaining_ap_orders_offer_a_bot_reason_and_pay_a_physical_contact() -> void:
	for row: Array in REMAINING:
		var id := String(row[0])
		var order := String(row[1])
		await friendly_flue(id, order)
