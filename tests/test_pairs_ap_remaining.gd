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
		var schools := (BOOK[id] as Array).map(func(sym): return GlyphBank.school_entry(sym).get("id", ""))
		t.eq("+".join(schools), order, id + " has the expected school order")
		var path := String(Pairs.table().get(order, {}).get("script", ""))
		t.eq(path, "res://scripts/duel/pairs/" + id + ".gd", order + " has its own pair script")
		t.check(ResourceLoader.exists(path), order + " pair script exists")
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
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "bot book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.6, "vel":Vector3.ZERO, "slot":0,
			"airborne":false, "down":false, "drawing":false, "ward":false}
		for ward in [false, true]:
			foe.ward = ward
			var offers := {}
			for reason: Dictionary in m.bot._pairs.reasons(me, foe):
				offers[reason.pair] = reason.form
			for row: Array in REMAINING:
				if ward:
					t.check(not offers.has(row[1]), row[1] + " respects Ward")
				else:
					t.eq(offers.get(row[1]), "bolt", row[1] + " offers a distant Bolt")
	await Kit.close(self, m)
