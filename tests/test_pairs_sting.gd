extends "res://tests/pair_robe_kit.gd"
const BATCH := ["sting"]


func test_sting_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.sting), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis then lightning")
	await forms_on_a_man(BATCH)


func test_sting_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("sting")


func test_sting_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "telekinesis" and c.spec.payload == "lightning" and c.spec.form == form, "paid " + form)


func test_sting_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.sting)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 18)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_sting_paid_next_pen_not_the_first_hit() -> void:
	var m := await duel()
	await lane(m, 5.2)
	var ci: CasterInput = m.inputs[1]
	var c := await cast_pair(m, BOOK.sting, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var h := ci.wand_hand()
		if t.check(await until(HZ, func(): return marks.has("armed") and ci.can_begin(h)), "a held wand buzzes before it fires"):
			t.check(not marks.has("snap"), "a charge waits")
			ci.press(h)
			t.check(marks.get("limp", "") == CastBody.side_of(h) and not ci.drawing and ci.cancel_reason == "sting", "live pen broke at stroke start")
			ci.unpress(h)
			await Kit.steps(self, HZ)
			ci.press(h)
			t.check(ci.drawing, "no second zap")
			ci.cancel()
			ci.unpress(h)
	await Kit.close(self, m)


func test_sting_earth_drains_the_tip() -> void:
	var m := await duel()
	await lane(m, 5.1)
	var ci := m.court.caster
	var c := await rival_casts(m, BOOK.sting)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("armed")), "rival armed the player's actual wand"):
			pairs_of(m).touch("earth", "blunt", ci.wizard.tip())
			await Kit.steps(self, 4)
			var h := ci.wand_hand()
			ci.press(h)
			t.check(marks.has("grounded") and not marks.has("snap") and ci.drawing, "earth contact spares the next stroke")
			ci.cancel()
			ci.unpress(h)
	await Kit.close(self, m)


func test_sting_swapping_the_live_weapon_trips_the_other_hand() -> void:
	var m := await duel()
	await lane(m, 5.3)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sting, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var old := m.wizard(1).wand_side()
		var w := m.wizard(1).held_wand()
		if t.check(await until(HZ, func(): return marks.has("armed")), "the object is charged"):
			t.check(f.swap_hands(), "a real hand-off")
			await Kit.steps(self, 6)
			t.check(w == m.wizard(1).held_wand() and old != m.wizard(1).wand_side() and marks.get("limp", "") == m.wizard(1).wand_side(), "the wrist changed, the charged item did not")
	await Kit.close(self, m)
