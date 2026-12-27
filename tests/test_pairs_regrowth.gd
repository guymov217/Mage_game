extends "res://tests/seed_bed_kit.gd"
const BATCH := ["regrowth"]


func test_regrowth_all_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.regrowth), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "life+fire")
	await forms_on_a_man(BATCH)


func test_regrowth_creatures() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("regrowth")


func test_regrowth_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await seed_ward("regrowth")


func test_regrowth_bot_choice() -> void:
	await seed_choice("life+fire")


func test_regrowth_ash_waits_for_the_current_occupant() -> void:
	for leave: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.2, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.regrowth, "bolt", f.torso.global_position)
		if seed_paid(c, "regrowth", "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("ash")), "dry soil takes a seed"):
				var at: Vector3 = marks.ash
				var fuse := Tuning.f("combo.life_fire.sprout_s")
				t.check(marks.has("flare") and marks.has("singe") and not marks.has("gripped"), "the impact burns but never binds")
				t.check(float(c._given[f.get_instance_id()]) <= c.budget, "one paid strike")
				f.teleport(at + Vector3.BACK * 3.65, true)
				await Kit.steps(self, roundi(fuse * HZ * 0.71))
				t.check(not marks.has("sprouted") and not marks.has("gripped"), "before the shoots all can leave")
				if not leave:
					f.teleport(at, true)
				if t.check(await until(HZ, func(): return marks.has("sprouted")), "one sprout after the warning"):
					t.eq(marks.has("gripped"), not leave, "the new location decides, never an old target ID")
					if marks.has("gripped") and not leave:
						var knot: Node = c.grips[0]
						t.check(not knot.burning and knot.left <= Tuning.f("life.grip_s") + 0.001, "live green strands have a finite span")
						pairs_of(m).touch("blades", "cut", knot.anchor + Vector3.UP * 0.1)
						t.check(knot.done and marks.get("released") == "cut", "cutting the lower stem is a real escape")
		await Kit.close(self, m)


func test_regrowth_water_stops_the_second_stage() -> void:
	var m := await duel()
	await lane(m, 5.5, 5.0)
	var c := await cast_pair(m, BOOK.regrowth, "bolt", m.wizard(1).f.torso.global_position)
	if seed_paid(c, "regrowth", "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("ash")), "live ash exists"):
			pairs_of(m).touch("water", "bolt", marks.ash)
			t.check(marks.has("doused") and c.beds.is_empty(), "rain takes away the actual bed")
			await Kit.steps(self, 3 * HZ)
			t.check(not marks.has("sprouted") and not marks.has("gripped"), "nothing can rise from wet ash")
	await Kit.close(self, m)


func test_regrowth_seed_is_vulnerable_in_flight() -> void:
	for school: String in ["fire", "water"]:
		var m := await duel()
		await lane(m, 8.1, 5.0)
		var c := await cast_pair(m, BOOK.regrowth, "bolt", m.wizard(1).f.torso.global_position)
		if seed_paid(c, "regrowth", "bolt") and t.check(not c.thrown.is_empty(), "live seed"):
			var p: SolidPieces.Piece = c.thrown[0]
			var marks: Dictionary = c.told
			var initial := p.mass_kg
			pairs_of(m).touch(school, "bolt", p.pos)
			if school == "fire":
				t.check(marks.has("withered") and p.in_flight() and p.mass_kg < initial, "only a light husk remains")
				t.check(await until(HZ, func(): return marks.has("husk")), "husk still travels to contact")
			else:
				t.check(marks.has("doused") and not p.in_flight(), "water puts out the seed entirely")
			await Kit.steps(self, HZ)
			t.check(not marks.has("ash") and not marks.has("paid_off") and not marks.has("gripped"), "no full impact or seed on either counter")
		await Kit.close(self, m)


func test_regrowth_coat_sows_under_the_attacker_only_in_reach() -> void:
	for close: bool in [false, true]:
		var m := await lab_match(BOOK.regrowth, {"foe":"still"})
		await lane(m, 5.0, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var c := await cast_pair(m, BOOK.regrowth, "imbue", f.torso.global_position, 0.16)
		if seed_paid(c, "regrowth", "imbue"):
			var marks: Dictionary = c.told
			if close:
				f.teleport(foot_of(me) + Vector3.RIGHT * 1.37, true)
				await Kit.steps(self, 10)
			var at := foot_of(f)
			tap_coat(m, me.torso)
			await Kit.steps(self, 14)
			t.check(marks.has("shed") and not marks.has("gripped"), "one coat response with delayed roots")
			t.eq(marks.has("backfire"), close, "a remote shooter is out of reach")
			t.eq(marks.has("ash"), close, "one patch only under a close assailant")
			if close and marks.has("ash"):
				t.check(at.distance_to(marks.ash) < 1.2 and marks.backfire == f, "the attacker carries the seed to his own footing")
		await Kit.close(self, m)


func test_sap_coat_finds_only_the_toad_that_struck_it() -> void:
	await story_contact("regrowth")
	await story_contact("regrowth", true)


func contact_effect(_id: String, marks: Dictionary, _cast: Node) -> void:
	t.check(marks.get("backfire") == marks.paid_off and marks.has("ash"), "a local strike seeds the actual assailant's feet")
