extends "res://tests/pair_robe_kit.gd"
const BATCH := ["scatter"]


func test_scatter_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.scatter), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "lightning then air")
	await forms_on_a_man(BATCH)


func test_scatter_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("scatter")


func test_scatter_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "lightning" and c.spec.payload == "air" and c.spec.form == form, "paid " + form)


func test_scatter_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.scatter)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 18)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_scatter_direct_shove_tracks_entry() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.scatter, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var best := 0.0
		for i in 14:
			await Kit.steps(self, 1)
			best = maxf(best, f.torso.linear_velocity.x)
		t.check(marks.has("blast") and marks.blast.x > 0.7 and best > 0.52, "pressure follows the arrival vector")
		t.eq(marks.get("pulses", 0), 1, "one burst per body")
	await Kit.close(self, m)


func test_scatter_pool_receives_a_local_burst() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	# Stay in the open lane. The perpendicular route can clip the
	# courtyard column at (3, 3.5) before the arc reaches the water.
	var at := foot_of(f) + Vector3.LEFT * 1.67
	var water: Node = pairs_of(m).water_floor
	var pool: Dictionary = water.lay(at, 0.58, 12.0)
	t.check(not pool.is_empty() and water.sees(f.torso.global_position, at + UP * 0.07), "a visible pool on real paving")
	var c := await cast_pair(m, BOOK.scatter, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 6)
		t.check(marks.has("blast") and int(marks.get("links", 0)) == 1, "the body is hit first and a single relay follows: %s" % [marks.keys()])
		t.check(float(pool.get("charge", 0.0)) > 0.0, "the actual pool receives the discharge")
		t.check(marks.get("relay", "") == "pool" and marks.has("pop") and marks.pop.distance_to(at) < 0.26, "a jump into water registers its own burst")
	await Kit.close(self, m)
