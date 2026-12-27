extends "res://tests/breeze_kit.gd"
const BATCH := ["spring_breeze"]


func test_spring_breeze_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.spring_breeze), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air+life")
	await forms_on_a_man(BATCH)


func test_spring_breeze_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("spring_breeze")


func test_spring_breeze_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await seed_ward("spring_breeze")


func test_spring_breeze_bot_choice() -> void:
	await breeze_choice("air+life")


func test_spring_breeze_ally_receives_newest_cut_only() -> void:
	var m := await duel()
	await lane(m, 5.4, 5.0)
	var f := m.wizard(1).f
	f.set_meta(&"duel_side", 0)
	f.set_meta(&"duel_players", 4)
	var c := await cast_pair(m, BOOK.spring_breeze, "bolt", f.torso.global_position)
	if seed_paid(c, "spring_breeze", "bolt"):
		var old := f.torso
		var fresh := f.by_name.shinL as VoxelPart
		old.open_wound(Vector3.ZERO, Vector3.UP, true, 2.0)
		fresh.open_wound(Vector3.ZERO, Vector3.UP, false)
		fresh.bleed = 1.0
		fresh.fracture = 1
		var marks: Dictionary = c.told
		var struck: Dictionary = c.struck
		var blood := f.blood
		await Kit.steps(self, HZ)
		t.check(marks.get("sealed") == fresh and fresh.bleed == 0.0 and old.artery > 0.0, "the newer wound closes even when a worse one is still open")
		t.check(fresh.fracture == 1 and f.blood <= blood and not marks.has("paid_off") and struck.is_empty(), "no bone repair, free blood or friendly pressure")
	await Kit.close(self, m)


func test_spring_breeze_earth_interrupts_the_front() -> void:
	var m := await duel()
	await lane(m, 7.3, 5.0)
	var c := await cast_pair(m, BOOK.spring_breeze, "bolt", m.wizard(1).f.torso.global_position)
	if seed_paid(c, "spring_breeze", "bolt") and t.check(not c.wind.gusts.is_empty(), "a travelling front exists"):
		var g: Dictionary = c.wind.gusts[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth", "blunt", g.from)
		t.check(c.wind.gusts.is_empty() and marks.has("blocked_front"), "earth breaks the pressure front")
		await Kit.steps(self, HZ)
		t.check(not marks.has("paid_off"), "nothing reaches the far body")
	await Kit.close(self, m)


func test_spring_breeze_restores_a_real_cut_grove_within_its_budget() -> void:
	await _breathe_over_grove(false)


func test_spring_breeze_fire_denies_the_stump() -> void:
	await _breathe_over_grove(true)


func _breathe_over_grove(burnt: bool) -> void:
	var m := await duel()
	await lane(m, 6.5, 5.0)
	var me := m.wizard(0).f
	var forest := await cast_pair(m, BOOK.grove, "bolt", m.wizard(1).f.torso.global_position)
	if not seed_paid(forest, "grove", "bolt"):
		await Kit.close(self, m)
		return
	var marks: Dictionary = forest.told
	await until(2 * HZ, func(): return marks.has("wood"))
	await Kit.steps(self, HZ / 2)
	if t.check(is_instance_valid(forest) and forest.stand.trees.size() >= 3, "a living paid stand"):
		var trunks: Array = forest.stand.trees.duplicate()
		trunks.sort_custom(func(a, b): return me.torso.global_position.distance_squared_to(a.at) < me.torso.global_position.distance_squared_to(b.at))
		var at: Vector3 = trunks[0].at
		var p := at + Vector3.UP
		var axis := (p - (forest.centre as Vector3)).slide(Vector3.UP).normalized() * 0.58
		var expires: float = forest.stand.expires
		var wall: Node = forest.stand.cover
		pairs_of(m).touch("blades", "cut", p, 8.0, p - axis)
		await Kit.steps(self, 8)
		t.check(marks.has("felled") and forest.sees(p - axis, p + axis), "a real opening before the breeze")
		var breeze := await cast_pair(m, BOOK.spring_breeze, "bolt", p)
		if seed_paid(breeze, "spring_breeze", "bolt"):
			var events: Dictionary = breeze.told
			if burnt:
				pairs_of(m).touch("fire", "bolt", at + Vector3.UP * 0.18)
				await Kit.steps(self, HZ)
				t.check(not events.has("resown") and is_instance_valid(forest) and forest.sees(p - axis, p + axis), "fire on the stump denies this gust")
				await Kit.close(self, m)
				return
			t.check(await until(HZ, func(): return events.has("resown")), "the cone reaches the actual stump")
			await Kit.steps(self, HZ / 2)
			if t.check(is_instance_valid(forest), "still inside the original lifetime"):
				var found := false
				for row: Dictionary in forest.stand.trees:
					if (row.at as Vector3).distance_to(at) < 0.1 and is_instance_valid(row.body):
						found = float(row.body.hp) > 0.0 and float(row.body.hp) <= float(row.body.hp_max) * Tuning.f("combo.air_life.regrow_frac") + 0.001
				t.check(found and not forest.sees(p - axis, p + axis), "partial-health wood really obstructs the lane")
				t.check(wall == forest.stand.cover and forest.stand.expires == expires, "same owner, wall slot and expiry")
	await Kit.close(self, m)


func test_spring_breeze_coat_responds_without_a_second_heal() -> void:
	var m := await lab_match(BOOK.spring_breeze, {"foe":"still"})
	await lane(m, 5.2, 5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m, BOOK.spring_breeze, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if seed_paid(c, "spring_breeze", "imbue"):
		var marks: Dictionary = c.told
		var p := f.by_name.shinL as VoxelPart
		p.open_wound(Vector3.ZERO, Vector3.UP, true, 1.0)
		tap_coat(m, f.torso)
		t.check(await until(24, func(): return marks.has("shed") and marks.has("sealed")), "the coat waits for actual contact")
		t.check(p.artery == 0.0 and not marks.has("paid_off"), "self wound closed with no distant push")
		p.artery = 1.0
		await Kit.steps(self, 17)
		t.check(p.artery > 0.0, "the spent stitch never refreshes")
	await Kit.close(self, m)


func test_leaf_coat_answers_a_real_toad_only() -> void:
	await story_contact("spring_breeze")
	await story_contact("spring_breeze", true)
