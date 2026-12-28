extends "res://tests/hour_lane_kit.gd"
const ID := "stone_hands"
const ORDER := "time+telekinesis"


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
	await hour_bot(ORDER)


func test_real_loose_stones_are_pitched_from_different_sides() -> void:
	var m := await duel()
	# Keep the forward stone clear of the courtyard column at (3, 3.5).
	await lane(m, 5.4, 5.9)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var totals: Dictionary = c._given
		var cap: float = c.budget
		var id := f.get_instance_id()
		if t.check(await until(HZ, func(): return marks.has("pressure")), "paid bubble landed"):
			var prior := float(totals.get(id, 0.0))
			var centre: Vector3 = c.pockets[0].a
			var a := hour_stone(m, centre + Vector3.BACK * 0.93)
			var b := hour_stone(m, centre + Vector3.FORWARD * 0.82)
			# The same three metre control along the open court, not into the perimeter.
			var outside := hour_stone(m, centre + Vector3.RIGHT * 3.0)
			var zone: Dictionary = c.pockets[0]
			t.check(c.inside(zone, a.global_position, 0.04, a) and c.inside(zone, b.global_position, 0.04, b),
				"both inner stones have an unobstructed path at pickup")
			t.check(centre.distance_to(outside.global_position) > float(zone.r) + 0.04 and c.sees(centre, outside.global_position.move_toward(centre, 0.16)),
				"the visible third stone is excluded by distance alone")
			var bag := [a.get_instance_id(), b.get_instance_id()]
			var sides := []
			var pitched := []
			var held := []
			pairs_of(m).said.connect(func(cast_: Node, event: String):
				if cast_ != c:
					return
				if event == "wound_debris":
					held.append(cast_.told.wound_debris)
				if event == "pitched" and cast_.told.pitched in bag:
					pitched.append(cast_.told.pitched)
					sides.append(cast_.parcels.back().dir))
			await Kit.steps(self, 10)
			t.check(a.has_meta(&"hour_debris") and b.has_meta(&"hour_debris") and outside.is_in_group(&"ammo"), "only inside rubble is taken")
			t.check(c.clockwork.speed(f) < 1.0 and f.grabbed_by == null and not marks.has("pitched"), "local slow before the stones fly, no grip")
			t.check(await until(HZ, func(): return marks.has("pelted") and sides.size() == 2), "real thrown piece hits")
			t.check(marks.get("pelted") in bag and marks.get("payload_contact") == id and sides.size() == 2 and sides[0].dot(sides[1]) < 0.68, "distinct crossing paths")
			t.check(float(totals.get(id, 0.0)) > prior and float(totals[id]) <= cap + 0.001, "debris pays from the same budget")
			await Kit.steps(self, 20)
			t.check(held.count(bag[0]) == 1 and held.count(bag[1]) == 1 and not held.has(outside.get_instance_id()), "two specific inner stones taken once, never the outer one")
			t.check(pitched.size() == 2 and pitched.has(bag[0]) and pitched.has(bag[1]), "one throw per physical piece")
			t.check(is_instance_valid(a) and is_instance_valid(b) and a.is_in_group(&"ammo") and b.is_in_group(&"ammo") and not a.freeze and not b.freeze, "both rocks have returned to physics")
	await Kit.close(self, m)


func test_arcane_breaks_the_hand_chaos_pops_the_clock() -> void:
	for school: String in ["arcane", "chaos"]:
		var m := await duel()
		await lane(m, 6.0, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("pressure")), "paid pocket"):
				var spot: Vector3 = c.pockets[0].a
				var rock := hour_stone(m, spot + Vector3.FORWARD * 0.72)
				if t.check(await until(16, func(): return marks.has("wound_debris")), "in the hand"):
					pairs_of(m).touch(school, "bolt", spot)
					t.check(rock.is_in_group(&"ammo") and not rock.has_meta(&"hour_debris") and not rock.freeze, "disarmed instantly")
					t.check(marks.has("hand_broken" if school == "arcane" else "popped"), "interrupted layer")
					t.check((c.clockwork.speed(f) < 1.0) == (school == "arcane"), "only Arcane leaves the time field")
					await Kit.steps(self, HZ)
					t.check(not marks.has("pitched"), "no stale pitch")
		await Kit.close(self, m)


func test_imbue_intercepts_a_real_incoming_stone_bolt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 5.2, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		var shot := stone_at(m, me.torso.global_position)
		if t.check(await until(HZ, func(): return marks.has("parry")), "hand meets the approaching missile"):
			t.check(marks.parry == shot.id and c.coat == 0.0 and shot.has_meta(&"catcher_hold"), "one actual shot consumes the coat before reaching the wearer")
			t.check(await until(HZ, func(): return marks.has("sent_back")), "the hand throws back")
			t.check(shot.caster == me and shot.vel.x > 0.0 and shot.has_meta(&"catcher_return") and not shot.can_sever, "reply is blunt, same projectile, new owner")
	await Kit.close(self, m)


func test_a_clean_floor_has_no_free_payload() -> void:
	var m := await duel()
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("pressure") and marks.has("silent") and not marks.has("pitched") and not marks.has("payload_contact"), "no rocks appear from nowhere")
		t.check(f.grabbed_by == null and not f.has_meta(&"hour_grip"), "no permanent control, no limb grip")
	await Kit.close(self, m)
