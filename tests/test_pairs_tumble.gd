extends "res://tests/pair_robe_kit.gd"
const BATCH := ["tumble"]


func test_tumble_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.tumble), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air then levitation")
	await forms_on_a_man(BATCH)


func test_tumble_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("tumble")


func test_tumble_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "air" and c.spec.payload == "levitation" and c.spec.form == form, "paid " + form)


func test_tumble_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.tumble)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_tumble_real_body_and_release() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("leaf")), "the pressure front picks up the opposing body"):
			t.eq(f.state, "down", "the articulated rig is loose")
			t.check(await until(2 * HZ, func(): return marks.has("dropped")), "the roll ends on its own")
			t.check(float(marks.get("distance", 0.0)) > 0.34, "real centre of mass travels")
			t.check(float(marks.get("spin", 0.0)) > 0.33, "the torso itself rotates")
			t.check(float(marks.get("dropped", INF)) < Tuning.f("levitation.max_drift_m") + 0.18, "one limited sweep")
	await Kit.close(self, m)


func test_tumble_gravity_stops_carry() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("leaf")), "a real paid gust has picked him up"):
			pairs_of(m).touch("gravity", "blunt", Knockback.com(f))
			t.check(marks.has("gravity") and c.rides.is_empty(), "gravity immediately ends all carry impulses")
			t.check(not RuneTrap.claim_control(f, 0.1), "a second control cannot catch him immediately")
	await Kit.close(self, m)


func test_tumble_earth_cancels_wind() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.tumble, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth", "blunt", c.ev.tip)
		await Kit.steps(self, HZ)
		t.check(marks.has("blocked_front") and not marks.has("pressure"), "earth at the mouth of the cone catches its pressure")
	await Kit.close(self, m)
