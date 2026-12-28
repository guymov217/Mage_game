extends "res://tests/gravity_kit.gd"
const Pilot := preload("res://tests/test_school_trawl.gd")
const ID := "trawl"
const ORDER := "telekinesis+gravity"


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
	await gravity_bot(ORDER)



func test_manual_floor_miss_steers_the_hand_and_collects_a_spent_shard() -> void:
	var pilot := Pilot.new()
	add_child(pilot)
	pilot.t = t
	var m := await duel()
	await lane(m, 6.1, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var home := pairs_of(m)
	var before_serial: int = home.serial
	var ev := await pilot._shoot(m, "haul")
	var c: Node = home.last
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		t.check(c.ev == ev and ev.has_meta(&"unique_pair") and not ev.has_meta(&"palm_cast") and not ev.has_meta(&"trawl_cast") and home.serial == before_serial + 1 and home.row_of(ev).is_empty(), "one paid trawl in the duel and no native ticket")
		if t.check(await until(HZ, func(): return marks.has("marker")), "the missed bolt leaves a hand on the floor"):
			var at: Vector3 = marks.marker
			var before := f.torso.global_position
			var side := (before - at).slide(UP).normalized().cross(UP)
			var start := at - side * 0.79 + UP * 0.085
			var chip := m.court.solid.spawn({"cast":92,"school":"earth","cls":"stone","pos":start,"form":"bolt","draw":false})
			chip.state = SolidPieces.REST
			chip.ground = true
			chip.vel = Vector3.ZERO
			pilot._aim(m.court, at + side * 2.65)
			await Kit.steps(self, HZ / 4)
			t.check(not marks.has("caught") and not marks.has("shard"), "warning before the first pull")
			if t.check(await until(HZ, func(): return marks.has("rolling")), "armed"):
				await Kit.steps(self, HZ / 4)
				if t.check(is_instance_valid(c) and c.fields.size() == 1, "one active hand"):
					var q: Dictionary = c.fields[0]
					var move: Vector3 = q.at - at
					t.check(move.dot(side) > 0.31 and move.length() <= Tuning.f("combo.trawl.speed_mps") * 0.29, "follows the changed aim at walking speed")
					t.check(marks.get("caught") == f and (f.torso.global_position - before).slide(UP).length() > 0.034, "a near miss reels the rival")
					t.check(chip.has_meta(&"trawl_load") and chip.pos.y > 0.17 and (chip.pos - start).dot(side) > 0.23, "the spent shard follows the hand")
					home.touch("arcane", "bolt", q.at + UP * float(q.lift))
					t.check(marks.has("broken") and marks.has("dropped") and c.pulls.is_empty(), "counter releases the body")
					t.check(not chip.has_meta(&"trawl_load") and chip.hits >= 1 and chip.state != SolidPieces.FLY, "stone released with no fresh hit")
					t.check(hits.is_empty(), "reeling a near miss is not a second impact")
	await Kit.close(pilot, m)
	pilot.free()


func test_carried_loose_cover_can_be_disarmed() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var p := hour_stone(m, mid + Vector3.FORWARD * 0.68 + UP * 0.18)
	var start := p.global_position
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return marks.has("packed")), "loose cover adopted"):
			await Kit.steps(self, 18)
			t.check(marks.get("gathered") == p and p.has_meta(&"hour_debris") and not p.is_in_group(&"ammo"), "one owner")
			t.check(p.global_position.distance_to(start) > 0.24, "cover moved")
			pairs_of(m).touch("arcane", "bolt", mid + UP * 0.48)
			t.check(marks.has("broken") and marks.get("freed") == p and not p.has_meta(&"hour_debris") and p.is_in_group(&"ammo"), "same stone returned")
	await Kit.close(self, m)


func test_school_trawl_keeps_the_first_seat_bolt_and_serial() -> void:
	var pilot := Pilot.new()
	add_child(pilot)
	pilot.t = t
	var m := await pilot._room()
	var home := pairs_of(m)
	var lab: Node = m.court.get_node("PartyMagic").lab
	if t.check(is_instance_valid(home) and is_instance_valid(lab), "both routes are mounted in the original lesson"):
		var before: int = home.serial
		var prior: int = lab.serial
		var ev := await pilot._shoot(m, "haul")
		if t.check(ev != null and ev.slot == 0, "the first seat releases its own paid lesson"):
			var ticket := int(ev.get_meta(&"trawl_cast", -1))
			var shot: SolidPieces.Piece = lab.last_body
			t.check(ticket == prior + 1 and lab.serial == ticket and not ev.has_meta(&"palm_cast"), "one native ticket in the drawn order")
			t.check(is_instance_valid(shot) and shot.cast == ticket and shot.has_meta(&"school_trial"), "the actual school projectile carries the ticket")
			t.check(home.serial == before and not ev.has_meta(&"unique_pair") and home.row_of(ev).is_empty(), "the registry never claims the lesson")
			t.check(lab.launch(ev) and lab.serial == ticket and lab.last_body == shot and ev.get_meta(&"trawl_cast", -1) == ticket, "re-entry cannot launch another body")
	await Kit.close(pilot, m)
	pilot.free()
