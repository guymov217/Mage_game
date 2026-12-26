extends "res://tests/pair_robe_kit.gd"
const BATCH := ["sling"]


func test_sling_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.sling), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "lightning then telekinesis")
	await forms_on_a_man(BATCH)


func test_sling_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("sling")


func test_sling_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "lightning" and c.spec.payload == "telekinesis" and c.spec.form == form, "paid " + form)


func test_sling_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.sling)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 18)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_sling_last_curve_not_ending() -> void:
	var script := preload("res://scripts/duel/pairs/sling.gd")
	var box := Rect2(0, 0, 120, 100)
	var points := PackedVector2Array([Vector2(100, 22), Vector2(4, 30), Vector2(10, 71), Vector2(103, 90), Vector2(-155, 148)])
	t.eq(script.curve(points, box), 1.0, "right curve, flick back left")
	for i in points.size():
		points[i].x = 120.0 - points[i].x
	t.eq(script.curve(points, box), -1.0, "the mirrored trace reverses the throw")


func test_sling_travels_sideways_and_releases() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sling, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ / 3, func(): return marks.has("swing")), "paid bolt takes a live ankle"):
			var from := Knockback.com(f)
			t.check(f.state == "down" and not RuneTrap.claim_control(f, 0.1), "shared control is spent")
			t.check(await until(HZ, func(): return marks.has("released")), "the grip opens")
			t.check((Knockback.com(f) - from).dot(marks.swing) > 0.1, "a real turn toward the indicated side")
			t.eq(marks.get("turns", 0), 1, "one swing")
	await Kit.close(self, m)


func test_sling_arcane_releases_a_moving_grip() -> void:
	var m := await duel()
	await lane(m, 5.2)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sling, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(24, func(): return not c.swings.is_empty()), "real gripping hand"):
			await Kit.steps(self, 7)
			pairs_of(m).touch("arcane", "blunt", c.swings[0].p.global_position)
			t.check(marks.has("cut") and c.swings.is_empty(), "the ankle is free before the throw")
			await Kit.steps(self, HZ)
			t.check(not marks.has("released") and not marks.has("crash"), "no planted impact after a cut")
	await Kit.close(self, m)


func test_sling_cannot_regrip_an_immune_ankle() -> void:
	var m := await duel()
	await lane(m, 5.1)
	var f := m.wizard(1).f
	t.check(RuneTrap.claim_control(f, 5.0), "an existing control owns the window")
	var c := await cast_pair(m, BOOK.sling, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 9)
		t.check(marks.has("tug") and not marks.has("swing"), "a tug, no new control")
	await Kit.close(self, m)
