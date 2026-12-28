extends "res://tests/mouth_kit.gd"
const ID := "sinkdoor"
const ORDER := "water+space"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await mouth_bot(ORDER)
	await friendly_flue(ID, ORDER)



func test_one_wet_drop_under_the_real_hit() -> void:
	var m := await duel()
	await lane(m, 6.0, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ, func(): return notes.get("passed") == f), "real body enters the water"):
			var a: Dictionary = c.trips[0]
			var q: Dictionary = a.door
			t.check(q.passes == 1 and notes.get("soaked") == f.get_instance_id() and pairs_of(m).water_floor.wet_at(q.at), "entry at the soaked patch")
			t.check(absf(f.torso.global_position.y - float(a.y) - Tuning.f("space.drop_height_m")) < 0.2 and f.has_meta(&"freefall_first"), "one whole-body fall")
			var art := []
			c.paint(art)
			t.check(art.size() > 132, "both lips and a falling wake")
			if t.check(await until(HZ * 2, func(): return notes.has("landing")), "the fall lands"):
				await Kit.steps(self, 5)
				t.check(not f.has_meta(&"floor_door_cast") and not f.has_meta(&"freefall_first"), "travel permission released")
				f.teleport(q.at, true)
				await Kit.steps(self, HZ / 3)
				t.check(hits.size() == 2 and q.passes == 1, "one jet and one landing, never repeated")
				if hits.size() == 2:
					t.check(hits[1].h.velocity.y < -1.0 and hits[0].h.momentum() + hits[1].h.momentum() <= cap + 0.001, "shared impact budget")
	await Kit.close(self, m)


func test_the_floor_is_an_entry_until_the_water_is_closed() -> void:
	for mode: String in ["walk", "ice", "arcane", "lift"]:
		var m := await duel()
		await lane(m, 8.1, 5.0)
		var f := m.wizard(1).f
		var mid := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
		var c := await cast_pair(m, BOOK[ID], "bolt", mid)
		if windy_paid(c, ID, "bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ, func(): return notes.has("mirror")), "floor shot left an entry"):
				var q: Dictionary = c.fields[0]
				if mode == "lift":
					t.check(not pairs_of(m).water_floor.take(q.at + UP * 0.17, 0.61).is_empty(), "the ordinary water spell removes it")
					await Kit.steps(self, 10)
				elif mode != "walk":
					pairs_of(m).touch(mode, "bolt", q.at)
					t.check(notes.has("frozen" if mode == "ice" else "sealed"), "counter closes the entry")
				f.teleport(q.at, true)
				await Kit.steps(self, HZ / 3)
				t.check(notes.has("passed") == (mode == "walk"), "grounded crossing " + mode)
		await Kit.close(self, m)


func test_real_loose_stone_makes_the_hidden_exit_visible() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("mirror")), "open"):
			var q: Dictionary = c.fields[0]
			var p := hour_stone(m, q.at + Vector3.FORWARD * 0.68 + UP * 0.12)
			if t.check(await until(HZ, func(): return notes.get("outlet") == p), "one real stone exits"):
				t.check(p.global_position.distance_to(q.exit) < 0.16, "over its own entrance")
				t.check(await until(HZ, func(): return notes.get("loose") == p), "same pickup falls back")
				t.check(p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris"), "pickup restored")
	await Kit.close(self, m)


func test_ice_deflects_a_jet() -> void:
	await payload_deflected(ID, "ice")
