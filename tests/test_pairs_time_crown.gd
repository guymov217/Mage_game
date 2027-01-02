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


func test_both_crossings_stop_and_go_on_with_their_speed() -> void:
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
					var stood = p.pos
					t.check(p.in_flight() and absf((p.pos - mid).dot(way)) < 0.95 and start.is_finite(), "the real shot enters the standing water")
					await Kit.steps(self, HZ / 3)
					t.check(p.pos.is_equal_approx(stood) and p.vel.is_zero_approx(), "and hangs still in it")
					if t.check(await until(HZ, func(): return not p.vel.is_zero_approx()), "the water goes on"):
						t.check(p.vel.dot(way) > 15.5, "and the shot with it at its old speed")
		await Kit.close(self, m)


## A loose lump of the room, as a smashed table leaves it.
func _lump(m: DuelMatch, at: Vector3, v: Vector3) -> RigidBody3D:
	var b = RigidBody3D.new()
	var box = BoxShape3D.new()
	box.size = Vector3.ONE * 0.14
	var shape = CollisionShape3D.new()
	shape.shape = box
	b.add_child(shape)
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD
	m.court.add_child(b)
	b.global_position = at
	b.linear_velocity = v
	b.angular_velocity = Vector3(2.0, 1.0, 0.0)
	return b


func _stop_in_flight(m: DuelMatch, c: Node) -> Dictionary:
	var at: Vector3 = c.told.crown
	var f = m.wizard(1).f
	f.teleport(foot_of(f) + Vector3(0.0, 0.95, 0.0), true)
	f.fall(1.2, true)
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.freeze:
			p.linear_velocity = Vector3(1.6, 1.8, 0.0)
	var fast = SpellPhysics.bolt({"cast": 411511, "school": "fire", "size": 1, "charge": 1.0, "from": at + Vector3(-1.9, 0.1, 1.0), "to": at + Vector3(4.0, 0.1, 1.0), "speed": 22.0, "J": 12.0, "draw": false, "caster": f})
	var slow = SpellPhysics.bolt({"cast": 411512, "school": "earth", "size": 1, "charge": 1.0, "from": at + Vector3(1.8, 0.0, -1.0), "to": at + Vector3(-4.0, 0.0, -1.0), "speed": 9.0, "J": 12.0, "draw": false, "caster": m.wizard(0).f})
	var lump = _lump(m, at + Vector3(-0.6, 0.35, -0.5), Vector3(2.5, 2.0, 0.0))
	return {"f": f, "fast": fast, "slow": slow, "lump": lump}


func test_everything_in_the_air_stops_and_goes_on_in_one_tick() -> void:
	for end: String in ["time", "retire", "ice", "chaos"]:
		var m = await duel()
		await lane(m, 6.0, 5.0)
		var c = await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
		if winter_paid(c, ID, "bolt") and t.check(await until(HZ, func(): return c.told.has("crown")), "the crown stands"):
			var o = _stop_in_flight(m, c)
			var f: Fighter = o.f
			var fast: SolidPieces.Piece = o.fast
			var slow: SolidPieces.Piece = o.slow
			var lump: RigidBody3D = o.lump
			t.check(await until(HZ / 3, func(): return c.air.count() >= 4), "two shots, a lump and a man hang (%s)" % [c.air.held.map(func(e): return e.kind)])
			var man = f.torso.global_position
			var spot = lump.global_position
			var shot = fast.pos
			await Kit.steps(self, HZ / 4)
			t.check(f.torso.global_position.distance_to(man) < 0.06 and lump.global_position.is_equal_approx(spot) and fast.pos.is_equal_approx(shot), "%s: nothing moves (man %.3f, %s, %s, ground %s air %.2f %s)" % [end, f.torso.global_position.distance_to(man), c.air.held.map(func(e): return e.kind), c.told.keys(), f.on_ground, f.air_time, f.state])
			var going = {}
			var tick = {"n": 0}
			match end:
				"retire":
					c.retire()
				"ice", "chaos":
					pairs_of(m).touch(end, "blunt", c.told.crown)
			for i in HZ + 10:
				tick.n = i
				if not going.has("fast") and (not fast.in_flight() or not fast.vel.is_zero_approx()): going["fast"] = i
				if not going.has("slow") and (not slow.in_flight() or not slow.vel.is_zero_approx()): going["slow"] = i
				if not going.has("lump") and not lump.freeze: going["lump"] = i
				if not going.has("man") and Knockback.com_velocity(f).length() > 0.5: going["man"] = i
				if going.size() == 4:
					break
				await Kit.steps(self, 1)
			t.check(going.size() == 4 and going.values().max() - going.values().min() <= (3 if end != "ice" else 40), "%s: all of it in the same instant %s" % [end, going])
			match end:
				"time", "retire":
					t.check(fast.vel.length() > 21.0 and fast.vel.normalized().dot(Vector3.RIGHT) > 0.99 and slow.vel.length() > 8.5 and slow.vel.normalized().dot(Vector3.LEFT) > 0.9, "each on its own way at its own speed")
					t.check(lump.linear_velocity.x > 2.0, "the lump too")
				"ice":
					t.check(not fast.in_flight() and not slow.in_flight() and c.told.has("shattered"), "the ice breaks with what it holds")
				"chaos":
					t.check(absf(fast.vel.length() - 22.0) < 0.6 and fast.vel.normalized().dot(Vector3.RIGHT) < 0.95, "chaos turns it, at the same speed")
			t.check(not fast.has_meta(&"catcher_hold") and not lump.has_meta(&"hour_debris"), "no mark is left on them")
			lump.queue_free()
		await Kit.close(self, m)


func test_who_walks_is_never_held() -> void:
	var m = await duel()
	await lane(m, 6.0, 5.0)
	var f = m.wizard(1).f
	var c = await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(await until(HZ, func(): return c.told.has("crown")), "the crown stands round him"):
		await Kit.steps(self, HZ / 2)
		t.check(not c.told.has("hangs_man") and not c.air.held.any(func(e): return e.kind == "man"), "his feet are on the floor (%s)" % [c.air.held.map(func(e): return e.kind)])
	await Kit.close(self, m)


func test_it_opens_on_a_shot_that_is_coming() -> void:
	var m = await duel()
	await lane(m, 9.0, 5.0)
	var own = m.wizard(0).f
	var f = m.wizard(1).f
	var mine = own.torso.global_position
	var p = SpellPhysics.bolt({"cast": 411513, "school": "fire", "size": 1, "charge": 1.0, "from": f.torso.global_position + Vector3(-0.7, 0.2, 0.0), "to": mine, "speed": 0.8, "J": 12.0, "draw": false, "caster": f})
	p.g = 0.0
	var c = await cast_pair(m, BOOK[ID], "bolt", p.pos)
	if winter_paid(c, ID, "bolt"):
		p.vel = p.pos.direction_to(mine) * 14.0
		t.check(await until(HZ, func(): return c.told.has("caught_in_air")), "the water opens round the shot")
		t.check(c.air.count() == 1 and p.vel.is_zero_approx() and p.in_flight(), "and it hangs there")
		await Kit.steps(self, HZ + 4)
		t.check(p.vel.length() > 13.0 or p.contacts > 0, "until the water goes on")
	await Kit.close(self, m)


func test_the_rune_throws_him_up_and_he_hangs_once() -> void:
	var m = await duel()
	await lane(m, 6.0, 5.0)
	var f = m.wizard(1).f
	var c = await cast_pair(m, BOOK[ID], "rune", foot_of(f))
	if winter_paid(c, ID, "rune"):
		var y = f.torso.global_position.y
		if t.check(await until(2 * HZ, func(): return c.told.has("tossed")), "he is thrown up"):
			t.check(await until(HZ, func(): return c.told.has("hangs_man")), "he stops with the drops")
			var high = f.torso.global_position.y - y
			t.check(high > 0.35, "over the floor (%.2f)" % high)
			await Kit.steps(self, HZ / 2)
			t.check(absf(f.torso.global_position.y - y - high) < 0.12, "and stays there")
			await Kit.steps(self, HZ)
			t.check(f.torso.global_position.y - y < 0.25 and f.alive, "then he comes down")
	await Kit.close(self, m)
