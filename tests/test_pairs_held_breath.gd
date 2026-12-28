extends "res://tests/hour_lane_kit.gd"
const ID := "held_breath"
const ORDER := "time+air"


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


func test_pocket_holds_mist_real_stone_and_enemy_missile_together() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pressure")), "paid landing"):
			var q: Dictionary = c.pockets[0]
			var at: Vector3 = q.a
			t.check(c.clockwork.speed(f) < 1.0 and not marks.has("blast"), "time first")
			var stone := hour_stone(m, at + Vector3.BACK * 0.71)
			var first := stone.global_position
			pairs_of(m).scar.smoke(at + Vector3.FORWARD * 0.66, 0.47, 3.0)
			var puff: Dictionary = pairs_of(m).scar.plumes.back()
			var missile := stone_at(m, m.wizard(0).f.torso.global_position)
			await Kit.steps(self, 16)
			t.check(stone.has_meta(&"hour_debris") and not stone.is_in_group(&"ammo") and first.distance_to(stone.global_position) > 0.012, "real stone winds up")
			t.check(missile.has_meta(&"catcher_hold") and marks.has("wound_mist") and puff.has("_wind_owner") and not marks.has("blast"), "fog and missile caught before the blow")
			var before: Vector3 = puff.at
			t.check(await until(2 * HZ, func(): return marks.has("blast")), "release on expiry")
			t.check(marks.get("blast") == 1.0 and not puff.has("_wind_owner") and (puff.at - before).dot(q.dir) > 0.74, "fog leaves along the streaks")
			t.check(is_instance_valid(stone) and not stone.freeze and stone.is_in_group(&"ammo") and stone.linear_velocity.dot(q.dir) > 1.0, "same stone returned to physics")
			t.check(marks.get("sent_back") == missile.id and not missile.has_meta(&"catcher_hold") and missile.caster == m.wizard(0).f, "the same missile is sent back")
	await Kit.close(self, m)


func test_earned_release_and_counters() -> void:
	for school: String in ["chaos", "earth"]:
		var m := await duel()
		await lane(m, 5.5, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if windy_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("pressure")), "wind locked"):
				var q: Dictionary = c.pockets[0]
				pairs_of(m).touch(school, "bolt", q.a)
				if school == "chaos":
					t.check(marks.has("popped") and float(marks.get("blast", 1.0)) < 0.63 and c.pockets.is_empty(), "early pop makes a smaller blast")
					t.check(c.turned.has(f.get_instance_id()) and c.turned[f.get_instance_id()] <= Tuning.f("combo.max_push"), "one bounded push on an exposed body")
				else:
					t.check(marks.has("banked") and c.clockwork.speed(f) < 1.0, "earth seals the air while time keeps running")
					await Kit.steps(self, 2 * HZ)
					t.check(marks.has("blocked_blast") and not marks.has("blast") and not marks.has("released"), "no delayed shove through the bank")
		await Kit.close(self, m)
