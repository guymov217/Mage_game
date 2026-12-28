extends "res://tests/tide_clock_kit.gd"
const ID := "time_crown"


func test_a_standing_splash_in_every_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "water then time")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await tide_coat(ID)


func test_rival_ward_and_neutral_ground() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await stop_tide(ID, "chaos")
	await stop_tide(ID, "ice")
	await tide_ally(ID)


func test_bot_alternatives() -> void:
	await tide_bot(true)


func test_same_spot_half_hit_and_at_most_one_echo() -> void:
	for leave: bool in [false, true]:
		var m := await duel()
		await lane(m, 5.2, 5.0)
		var f := m.wizard(1).f
		var hits := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
			if who == f and h.get_meta(&"pair", "") == "water+time":
				hits.append(h))
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			var cap: float = c.budget
			if t.check(await until(HZ, func(): return events.has("crown") and not hits.is_empty()), "first splash"):
				var at: Vector3 = events.crown
				t.check(not f.has_meta(&"hour_grip") and c.clockwork.rate(at) == 1.0 and c.clockwork.rate(at, true) < 1.0, "no body slow")
				t.check(hits.size() == 1 and hits[0].wet > 0.0 and hits[0].momentum() <= cap * 0.5 + 0.02, "the first half is wet")
				if leave:
					f.teleport(foot_of(f) + Vector3.BACK * 2.4, true)
				await Kit.steps(self, HZ / 2)
				t.eq(hits.size(), 1, "no early echo")
				await Kit.steps(self, HZ)
				t.check(events.has("collapse") and (events.collapse as Vector3).is_equal_approx(at), "the same place")
				if leave:
					t.check(events.has("escaped") and not events.has("replay") and hits.size() == 1, "walking through spends the echo")
				elif t.check(hits.size() == 2 and events.has("replay"), "one delayed return"):
					t.check(hits[1].has_meta(&"time_echo") and hits[1].wet > 0.0 and hits[1].wet < hits[0].wet, "payload share only")
					t.check(hits[0].momentum() + hits[1].momentum() <= cap + 0.01, "one budget")
		await Kit.close(self, m)


func test_local_ice_or_chaos_cancels_the_unpaid_half() -> void:
	for school: String in ["ice", "chaos"]:
		var m := await duel()
		await lane(m, 5.6, 5.0)
		var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var events: Dictionary = c.told
			if t.check(await until(HZ, func(): return events.has("crown")), "a real held splash"):
				var at: Vector3 = events.crown
				pairs_of(m).touch(school, "blunt", at)
				t.check(c.clockwork.rate(at, true) == 1.0 and events.has("shattered" if school == "ice" else "popped"), "immediate local counter")
				await Kit.steps(self, HZ + HZ / 3)
				t.check(not events.has("replay") and not events.has("collapse"), "no phantom echo")
		await Kit.close(self, m)


func test_both_crossings_spend_local_time_and_leave_with_their_speed() -> void:
	for reverse: bool in [false, true]:
		var m := await lab_match(BOOK[ID], {"foe":"still"})
		await lane(m, 7.8, 5.0)
		var own := m.wizard(0).f
		var rival := m.wizard(1).f
		var c := await cast_pair(m, BOOK[ID], "imbue", rival.torso.global_position, 0.16)
		if winter_paid(c, ID, "imbue") and t.check(_story_receipt(c, ID, "imbue"), "paid Time coat in the full book"):
			winter_hit(own, own.torso, 8.0)
			if t.check(c.told.has("shed") and c.pockets.size() == 1, "a real contact suspends one splash"):
				var mid: Vector3 = c.told.crown
				own.teleport(foot_of(own) + Vector3.BACK * 2.4, true)
				await Kit.steps(self, 4)
				var way := Vector3.RIGHT if reverse else Vector3.LEFT
				var p := SpellPhysics.bolt({"cast": 411510, "school":"earth", "size":1, "charge":1.0, "from":mid - way * 0.94,
					"to":mid + way * 1.81, "speed":16.0, "J":12.0, "draw":false, "caster":own if reverse else rival})
				if t.check(p != null, "a swept crossing"):
					var start := p.pos
					await Kit.steps(self, HZ / 6)
					t.check(p.in_flight() and absf((p.pos - mid).dot(way)) < 0.7 and p.pos.distance_to(start) > 0.1, "the real shot crawls through the suspended water")
					await Kit.steps(self, HZ / 3)
					t.check((p.pos - mid).dot(way) > 0.76 and p.vel.dot(way) > 15.5, "full speed after leaving")
		await Kit.close(self, m)
