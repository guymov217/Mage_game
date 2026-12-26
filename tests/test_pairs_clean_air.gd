extends "res://tests/pair_robe_kit.gd"
const Mist := preload("res://scripts/duel/pairs/steam.gd")
const BATCH := ["clean_air"]


func test_clean_air_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.clean_air), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "levitation then air")
	await forms_on_a_man(BATCH)


func test_clean_air_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("clean_air")


func test_clean_air_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "levitation" and c.spec.payload == "air" and c.spec.form == form, "paid " + form)


func test_clean_air_facing_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.clean_air)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "ward eats both halves")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_clean_air_windows_in_real_steam() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.clean_air, "wall", foot_of(f) - Vector3.RIGHT * 3.5)
	if _paid(c, "wall") and t.check(c.pockets.size() >= 3, "a row of windows"):
		t.check(c.lasting and not c.retired, "the entire wall takes one lasting slot")
		var q: Dictionary = c.pockets[c.pockets.size() >> 1]
		var a: Vector3 = q.at
		var across: Vector3 = c.flat_aim()
		var steam := Mist.new(c)
		c.add_child(steam)
		steam.burst(a, 19, 0.1, 0.52, 3.4)
		var remote := a + across * 3.0
		steam.burst(remote, 19, 0.1, 0.52, 3.4)
		var left := a - across * 0.65
		var right := a + across * 0.65
		t.check(steam.obscures(left, right), "real parcels initially hide the line")
		await Kit.steps(self, 12)
		t.check(c.told.has("window"), "the paid wall moved real steam")
		t.check(not steam.obscures(left, right) and not steam.obscures(right, left), "either seat sees through the opening")
		t.check(steam.obscures(remote - across * 0.65, remote + across * 0.65), "far fog still hides")
		t.check(not c.told.has("pop") and c.struck.is_empty(), "the window does not harm anyone by sight")
		f.teleport(Vector3(a.x, 0.0, a.z), true)
		var marks: Dictionary = c.told
		t.check(await until(HZ, func(): return marks.has("pop")), "a body breaks the membrane")
		if is_instance_valid(c):
			t.check(c.struck.size() == 1 and c._fanned.size() == 1, "one puncture and one radial push")
	await Kit.close(self, m)


func test_clean_air_earth_damps_but_keeps_skin() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.clean_air, "bolt", f.torso.global_position)
	if _paid(c) and t.check(c.pockets.size() == 1, "one launched pocket"):
		var marks: Dictionary = c.told
		var cap := float(c.cfg.blast_mps) * float(c.cfg.earth_k)
		pairs_of(m).touch("earth", "blunt", c.pockets[0].at)
		t.check(await until(2 * HZ, func(): return marks.has("pop")), "sealing earth does not cancel the orb")
		t.check(marks.has("damp") and marks.has("seal"), "earth dulled the gust but the soft thump still lands")
		t.check(float(marks.get("pop_speed", INF)) <= cap + 0.001, "reduced push stays within the damped cap")
	await Kit.close(self, m)


func test_clean_air_gravity_falls_before_contact() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.clean_air, "bolt", f.torso.global_position)
	if _paid(c) and t.check(c.pockets.size() == 1, "a free pocket"):
		var marks: Dictionary = c.told
		var p: Vector3 = c.pockets[0].at
		pairs_of(m).touch("gravity", "blunt", p)
		if t.check(await until(HZ, func(): return marks.has("floor")), "the falling orb meets a real solid surface"):
			t.check(marks.floor.y < p.y - 0.25, "gravity changes height")
			t.check(marks.has("weight") and not marks.has("paid_off") and not marks.has("seal"), "a dropped orb cannot damage a distant body")
	await Kit.close(self, m)


func test_clean_air_fan_shares_one_cast() -> void:
	var m := await duel()
	await lane(m, 9.0)
	var c := await cast_pair(m, BOOK.clean_air, "burst", m.wizard(1).f.torso.global_position)
	if _paid(c, "burst") and t.check(c.pockets.size() == 3, "the three windows start together"):
		t.check(c.lasting and not c.retired, "all windows have one lifetime owner")
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("parked")), "the fan parks without a target"):
			await Kit.steps(self, 5)
			if t.check(is_instance_valid(c) and c.pockets.size() == 3, "all three are hanging"):
				var first: Vector3 = c.pockets[0].at
				t.check(first.distance_to(c.pockets[2].at) > 2.0, "three distinct lanes")
				await Kit.steps(self, 12)
				t.check(first.is_equal_approx(c.pockets[0].at), "no vertical drop or change of heading")
	await Kit.close(self, m)


func test_clean_air_sand_only_opens_on_the_sight_line() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var at := foot_of(f) - Vector3.RIGHT * 3.65
	var sand := await cast_pair(m, BOOK.sandblast, "wall", at)
	if t.check(is_instance_valid(sand) and not sand.curtain.is_empty(), "a real sand curtain"):
		var base: Vector3 = sand.curtain.at + Vector3.UP * 1.1
		var dir: Vector3 = sand.curtain.dir
		var side := dir.cross(Vector3.UP) * minf(float(sand.curtain.wide) * 0.88, 1.93)
		t.check(sand.obscures(base - dir, base + dir), "initially opaque")
		var c := await cast_pair(m, BOOK.clean_air, "bolt", base + dir * 2.0)
		if _paid(c):
			var marks: Dictionary = c.told
			if t.check(await until(2 * HZ, func(): return marks.has("window") and is_instance_valid(sand) and not sand.curtain.is_empty() and not sand.obscures(base - dir, base + dir)), "the air pocket crosses the falling sand"):
				t.check(is_instance_valid(sand) and not sand.obscures(base - dir, base + dir), "the actual centre opens")
				if side.length() > Tuning.f("combo.clean_air.radius_m") + 0.23:
					t.check(sand.obscures(base + side - dir, base + side + dir), "the curtain still hides at the side")
				# A moving pocket refreshes the hole until its trailing edge
				# clears the curtain. The curtain must still be active on refill.
				t.check(await until(HZ, func(): return (is_instance_valid(sand) and not sand.curtain.is_empty()
					and sand._air_windows.is_empty() and sand.obscures(base - dir, base + dir))), "falling grains refill the vacated hole")
	await Kit.close(self, m)
