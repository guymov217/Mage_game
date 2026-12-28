extends "res://tests/hearth_kit.gd"
const ID := "furnace"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "fire then gravity")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)
	await story_contact(ID, false, "shed", true)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await quarry_friends(ID)


func test_bot_alternatives() -> void:
	await hearth_bot(true)


func test_release_beside_another_live_well() -> void:
	await free_once(ID)
	await preguarded(ID)


func test_wet_flight_never_opens_a_well() -> void:
	var m := await duel()
	await lane(m, 7.5, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(not c.thrown.is_empty(), "actual fireball"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("water", "bolt", p.pos + UP * 3.5)
		t.check(p.in_flight(), "a clean miss leaves it airborne")
		pairs_of(m).touch("water", "bolt", p.pos)
		t.check(not p.in_flight() and marks.has("quenched"), "the travelling body is gone")
		await Kit.steps(self, HZ)
		t.check(not marks.has("well") and not marks.has("paid_off"), "no deferred phantom impact")
	await Kit.close(self, m)


func test_heat_on_contact_light_and_local_water() -> void:
	for counter: String in ["light", "water"]:
		var m := await duel()
		await lane(m, 6.2, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("well")), "hot core at real contact"):
				var at: Vector3 = c.wells[0].mid
				t.check(marks.collapsed.distance_to(at) < 0.02 and marks.has("landed") and marks.has("singed"), "pressure and the first actual fire spot")
				var due := float(c.burns[f.get_instance_id()])
				t.check(due - float(c.age) >= 3.0 / Tuning.f("combo.furnace.burn_dps_cap") - 0.04, "fire tick interval is capped per body")
				pairs_of(m).touch(counter, "bolt", at + UP * 3.21)
				t.check(c.wells.size() == 1, "too far to break")
				pairs_of(m).touch(counter, "bolt", at)
				t.check(c.wells.is_empty() and c.pulls.is_empty() and marks.has("broken" if counter == "light" else "quenched"), "local counter ends heat and grip")
		await Kit.close(self, m)


func test_spent_stone_is_drawn_not_rearmed() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 8.7, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "raise", at)
	if winter_paid(c, ID, "raise") and t.check(_story_receipt(c, ID, "raise"), "the room accepted the raised weight"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("well")), "a new rising core"):
			var origin: Vector3 = c.wells[0].mid
			var p := m.court.solid.spawn({"mat":"stone_chunk", "school":"earth", "pos":origin + Vector3.FORWARD * 1.31,
				"vel":Vector3.ZERO, "mass_kg":0.36, "size_m":0.19, "g":0.0})
			p.hits = 1
			p.state = SolidPieces.REST
			p.rest_t = -7.0
			var initial := p.pos
			var spent := await until(HZ / 2, func(): return marks.get("debris") == p.id)
			t.check(spent and p.hits == 1 and p.vel.dot(origin - initial) > 0.05, "spent debris really turns in")
			await Kit.steps(self, HZ / 4)
			t.check(c.wells[0].mid.y > origin.y and (c.wells[0].mid - origin).slide(UP).length() > 0.07, "rise and drift")
			await Kit.steps(self, HZ * 2)
			t.check(marks.has("cold"), "even a moving furnace cools")
	await Kit.close(self, m)
