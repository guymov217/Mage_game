extends "res://tests/breeze_kit.gd"
const Mist := preload("res://scripts/duel/pairs/steam.gd")
const BATCH := ["fan_leaf"]


func test_fan_leaf_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.fan_leaf), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "life+air")
	await forms_on_a_man(BATCH)


func test_fan_leaf_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("fan_leaf")


func test_fan_leaf_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await seed_ward("fan_leaf")


func test_fan_leaf_bot_choice() -> void:
	await breeze_choice("life+air")


func test_fan_leaf_actual_steam_and_light_flight_obey_the_wind() -> void:
	var m := await duel()
	await lane(m, 9.2, 5.0)
	var f := m.wizard(1).f
	var mark := foot_of(f) - Vector3.RIGHT * 4.56
	var c := await cast_pair(m, BOOK.fan_leaf, "wall", mark)
	if seed_paid(c, "fan_leaf", "wall") and t.check(c.leaves.size() >= 3, "the hedge has physical fans"):
		var q: Dictionary = c.leaves[c.leaves.size() >> 1]
		var eye: Vector3 = q.eye
		var d: Vector3 = q.dir
		var front := eye + d * 1.81
		var back := eye - d * 1.81
		var side := d.cross(Vector3.UP)
		var steam := Mist.new(c)
		c.add_child(steam)
		steam.burst(front, 19, 0.08, 0.49, 3.7)
		steam.burst(back, 19, 0.08, 0.49, 3.7)
		t.check(steam.obscures(front - d * 0.4, front + d * 0.4), "real vapour before the hedge opens")
		t.check(await until(2 * HZ, func(): return c.told.has("cleared")), "moving wind caught live steam")
		t.check(not steam.obscures(front - d * 0.4, front + d * 0.4), "the mouth of a forward fan clears")
		t.check(steam.obscures(back - d * 0.4, back + d * 0.4), "fog behind the stalks stays")
		var loose := m.court.solid.spawn({"cast":7639, "mat":"stone_pebble", "school":"earth", "pos":front, "mass_kg":0.14,
			"size_m":0.08, "vel":side * 0.9, "clash":false})
		loose.g = 0.0
		var heavy := m.court.solid.spawn({"cast":7640, "mat":"stone_pebble", "school":"earth", "pos":front + side * 0.46,
			"mass_kg":2.4, "size_m":0.08, "vel":side * 0.9, "clash":false})
		heavy.g = 0.0
		await Kit.steps(self, 11)
		t.check(c.told.has("flutter") and loose.vel.dot(d) > 0.07, "loose matter changes velocity")
		t.check(absf(heavy.vel.dot(d)) < 0.03 and c.struck.is_empty(), "the same breeze cannot throw a heavy stone or hit a remote man")
		steam.burst(front, 19, 0.08, 0.49, 2.6)
		await Kit.steps(self, roundi(HZ * 0.33))
		t.check(not steam.obscures(front - d * 0.4, front + d * 0.4), "later vapour moves again on a fresh beat")
	await Kit.close(self, m)


func test_fan_leaf_plant_survives_one_shove_but_not_fire_or_an_edge() -> void:
	for school: String in ["blades", "fire"]:
		var m := await duel()
		await lane(m, 5.4, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.fan_leaf, "bolt", f.torso.global_position)
		if seed_paid(c, "fan_leaf", "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("planted")), "one living palm"):
				t.check(c.lasting and c.leaves.size() == 1 and marks.has("paid_off") and marks.has("pod"), "contact then one zone")
				var spent: float = c._given[f.get_instance_id()]
				await Kit.steps(self, HZ / 2)
				t.check(spent > 0.0 and spent <= c.budget and c._given[f.get_instance_id()] == spent, "no repeated body damage")
				var q: Dictionary = c.leaves[0]
				var p := (q.at as Vector3).lerp(q.eye, 0.56)
				pairs_of(m).touch(school, "cut" if school == "blades" else "bolt", p)
				t.check(c.leaves.is_empty() and marks.has("cut" if school == "blades" else "burnt"), "destroy the stalk to end the fan")
				t.check(RuneTrap.claim_control(f, 0.1), "the fan never took a control claim")
		await Kit.close(self, m)


func test_fan_leaf_burning_the_live_seed_prevents_a_plant() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK.fan_leaf, "bolt", m.wizard(1).f.torso.global_position)
	if seed_paid(c, "fan_leaf", "bolt") and t.check(not c.thrown.is_empty(), "live travelling pod"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("fire", "bolt", c.thrown[0].pos)
		await Kit.steps(self, HZ)
		t.check(marks.has("burnt_seed") and not marks.has("paid_off") and not marks.has("planted"), "no leaf after the husk burns")
	await Kit.close(self, m)


func test_fan_leaf_friendly_contact_plants_without_shoving() -> void:
	var m := await duel()
	await lane(m, 5.8, 5.0)
	var f := m.wizard(1).f
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)
	var c := await cast_pair(m, BOOK.fan_leaf, "bolt", f.torso.global_position)
	if seed_paid(c, "fan_leaf", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("planted")), "an ally can receive a fan"):
			t.check(c.struck.is_empty() and not marks.has("paid_off") and not marks.has("pod"), "no harmful pressure on a friend")
	await Kit.close(self, m)


func test_fan_leaf_cape_follows_then_sheds_on_a_real_contact() -> void:
	var m := await lab_match(BOOK.fan_leaf, {"foe":"still"})
	await lane(m, 5.0, 5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.fan_leaf, "imbue", f.torso.global_position, 0.16)
	if seed_paid(c, "fan_leaf", "imbue") and t.check(c.leaves.size() == 1, "a cape on the caster"):
		var marks: Dictionary = c.told
		me.teleport(foot_of(me) + Vector3.BACK * 1.7, true)
		await Kit.steps(self, 9)
		t.check(me.torso.global_position.distance_to(c.leaves[0].eye) < 0.49, "the working fan moved with its owner")
		f.teleport(foot_of(me) + Vector3.RIGHT * 1.4, true)
		await Kit.steps(self, 9)
		tap_coat(m, me.torso)
		t.check(await until(22, func(): return marks.has("shed") and marks.has("pod")), "the actual close attacker receives the pod")
	await Kit.close(self, m)


func test_fan_leaf_a_new_earth_wall_blocks_the_breeze() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var c := await cast_pair(m, BOOK.fan_leaf, "wall", foot_of(m.wizard(1).f) - Vector3.RIGHT * 4.28)
	if seed_paid(c, "fan_leaf", "wall") and t.check(c.leaves.size() >= 3, "hedge planted first"):
		var q: Dictionary = c.leaves[c.leaves.size() >> 1]
		var a: Vector3 = q.eye
		var d: Vector3 = q.dir
		var box := BoxShape3D.new()
		box.size = Vector3(0.31, 2.6, 7.6)
		Breakable.make(m.court, "ac_low_wall", "stone", q.at + d * 1.43, 0.0, box, Vector3.UP * 1.3, [], {}, false)
		var behind := a + d * 2.63
		var fog := Mist.new(c)
		c.add_child(fog)
		fog.burst(behind, 19, 0.07, 0.52, 3.7)
		await Kit.steps(self, HZ)
		t.check(not c.sees(a, behind), "stone obstructs this lane")
		t.check(fog.obscures(behind - d * 0.5, behind + d * 0.5) and not c.told.has("cleared"), "the working fan cannot move vapour through stone")
	await Kit.close(self, m)


func test_leaf_coat_answers_a_real_toad_only() -> void:
	await story_contact("fan_leaf")
	await story_contact("fan_leaf", true)
