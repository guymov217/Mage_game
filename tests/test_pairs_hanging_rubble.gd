extends "res://tests/return_kit.gd"
const ID := "hanging_rubble"


func test_quarry_in_each_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "time then earth")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await quarry_friends(ID)


func test_bot_alternatives() -> void:
	await quarry_bot(false)


func test_coat_stops_a_real_bolt_not_the_next_one() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.3, 5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue"):
		var marks: Dictionary = c.told
		var received := []
		m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
			if who == me and h.caster_id == 1:
				received.append(h))
		t.check(c in m.court.solid.blade_walls and c.mantle.size() == 6, "six visible gaps around the wearer")
		var shot := stone_at(m, me.torso.global_position)
		if t.check(shot != null and await until(HZ, func(): return marks.has("blocked")), "first real bolt stopped"):
			t.check(shot.state == SolidPieces.GONE and received.is_empty() and c.coat <= 0.0 and c.mantle.is_empty() and c not in m.court.solid.blade_walls, "no damage, no second shield")
			var next := stone_at(m, me.torso.global_position)
			t.check(next != null and await until(HZ, func(): return not received.is_empty()), "the second shot lands")
	await Kit.close(self, m)


func test_bite_has_no_fake_missile_or_remote_reply() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var f := d.wizard.f
	var c := await coat_in_room(d, a, BOOK[ID])
	if winter_paid(c, ID, "imbue"):
		f.teleport(a.pos().slide(UP) + a.brain.gaze_axis().slide(UP).normalized() * 1.42, true)
		await Kit.steps(self, 3)
		f.untouchable = false
		d.strike(a, "earth", 0.4)
		d.yard.hits.drain()
		await Kit.steps(self, 5)
		t.check(c.lasting and c.coat > 0.0 and c.told.has("shed") and c.struck.is_empty() and not c.told.has("blocked"), "a bite reaches flesh and spends no rock")
	await shut(d)


func test_falling_stone_reuses_earth_budget() -> void:
	for escape: bool in [true, false]:
		var m := await duel()
		await lane(m, 6.5, 5.0)
		var f := m.wizard(1).f
		var hits := quarry_hits(m, f, "time+earth")
		var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
		if winter_paid(c, ID, "bolt"):
			var marks: Dictionary = c.told
			var limit: float = c.budget * Tuning.f("combo.payload_share")
			var moved := []
			c.body_affected.connect(func(who: Fighter): moved.append(who))
			if t.check(await until(HZ, func(): return marks.has("hit") and not hits.is_empty()), "a travelling bolt lands"):
				t.check(c.clockwork.speed(f) < 1.0 and not c.blocks.is_empty() and marks.has("time_slow"), "one actual local clock")
				var at: Vector3 = c.blocks[0].at
				var centre := Vector3(at.x, 0.0, at.z)
				var rocks: Array = c.blocks.duplicate()
				await Kit.steps(self, HZ / 2)
				t.check(not c.dropped and hits.size() == 1 and is_instance_valid(rocks[0].body) and rocks[0].body.global_position.is_equal_approx(at), "real solid held in place")
				f.teleport(centre + (Vector3.FORWARD * 3.2 if escape else Vector3.ZERO), true)
				await Kit.steps(self, 8)
				t.check((c.clockwork.speed(f) == 1.0) == escape, "walking out releases the clock")
				if t.check(await until(HZ + HZ / 2, func(): return marks.has("released")), "deadline releases all"):
					t.check(c.blocks.is_empty() and not f.has_meta(&"hour_grip") and not c.thrown.is_empty(), "gravity resumes, no second control")
					await Kit.steps(self, HZ)
					if escape:
						t.check(hits.size() == 1 and not marks.has("landed"), "the stones stayed behind")
					else:
						t.check(hits.size() == 2 and marks.has("landed") and hits[1].part == marks.landed, "a real falling stone reached its own limb")
					t.check(moved == [f], "no second shove")
					check_quarry_cap(hits, limit)
		await Kit.close(self, m)


func test_wall_is_solid_until_air_opens_a_window_or_chaos_drops_it() -> void:
	for air: bool in [true, false]:
		var m := await duel()
		await lane(m, 8.7, 5.0)
		var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
		var c := await cast_pair(m, BOOK[ID], "wall", at)
		if winter_paid(c, ID, "wall"):
			var marks: Dictionary = c.told
			t.check(c.blocks.is_empty() and c.struck.is_empty(), "a safe warning")
			if t.check(await until(HZ, func(): return marks.has("hung")), "floating wall"):
				await Kit.steps(self, 3)
				var q: Dictionary = c.blocks[c.blocks.size() >> 1]
				var point: Vector3 = q.at
				var d: Vector3 = c.flat_aim()
				t.check(is_instance_valid(q.body) and not c.sees(point - d, point + d), "a real opaque block")
				if air:
					var start: int = c.blocks.size()
					pairs_of(m).touch("air", "burst", point)
					await Kit.steps(self, 4)
					t.check(not is_instance_valid(q.body) and marks.has("scattered") and c.sees(point - d, point + d), "a new open lane")
					t.check(not c.blocks.is_empty() and c.blocks.size() < start and not c.dropped, "only in reach")
				else:
					var due: float = c.deadline
					pairs_of(m).touch("chaos", "burst", point)
					t.check(marks.has("popped") and float(marks.released) < due and not c.thrown.is_empty(), "early gravity")
					var rock: SolidPieces.Piece = c.thrown[0]
					t.check(rock.in_flight() and rock.g > 0.0 and rock.vel.y < 0.0, "swept gravity piece")
					pairs_of(m).touch("air", "burst", rock.pos)
					t.check(not rock.in_flight() and marks.has("scattered"), "air also scatters the falling body")
		await Kit.close(self, m)


func test_real_wall_shot_and_safe_retirement() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "wall", at)
	if winter_paid(c, ID, "wall"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("hung")), "wall ready"):
			await Kit.steps(self, 3)
			var rocks: Array = c.blocks.duplicate()
			var q: Dictionary = rocks[rocks.size() >> 1]
			var shot := stone_at(m, q.at)
			t.check(shot != null and await until(HZ, func(): return marks.has("blocked")), "an aimed, moving shot meets the hanging stone")
			c.retire()
			await Kit.steps(self, 3)
			for rock: Dictionary in rocks:
				t.check(not is_instance_valid(rock.body), "no invisible collision after retiring")
			t.check(not marks.has("released"), "retirement cancels danger")
	await Kit.close(self, m)
