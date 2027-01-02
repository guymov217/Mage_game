extends "res://tests/duel_a_kit.gd"
## The copper boiler comes down (scripts/ordan/maps/things/boiler.gd): on many people, many times, within the one limit; and after
## the round is over, on somebody whom it may only move aside. The rest of it: test_thing_boiler.gd.
const Kit := preload("res://tests/duel_c_kit.gd")
const Things := preload("res://scripts/ordan/maps/map_things.gd")
const Boiler := preload("res://scripts/ordan/maps/things/boiler.gd")
const Look := preload("res://tests/thing_kit.gd")


func _room(more := {}) -> DuelMatch:
	var guest: bool = more.get("replica", false)
	var o := {"mode": "net", "arena": "alchemy_lab", "party": true, "players": 4, "round_s": 60.0, "final_test_at_s": 59.0,
		"dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(self, o)
	m._fight()
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m


func _b(m: DuelMatch) -> Boiler:
	return m.court.things.things[0] if m.court.things != null else null


func _until(m: DuelMatch, age: float) -> void:
	var b := _b(m)
	while b.state == Things.ACTIVE and m.court.things.age_of(b) < age:
		await Kit.steps(self, 1)


func _off(b: Boiler, from: Vector3, J := 70.0) -> void:
	b.shells[0].struck(b.position + from + Vector3.UP * 1.2, J, -from.normalized())


## It comes down on people again and again: in halls of 4 and of 6 seats, in the middle of them and at the edge of the ring, however
## they stood. Nobody is without control for more than the limit, and who is up stays up. (LANDINGS=n: so many in each hall.)
func test_many_landings_keep_the_limit() -> void:
	var rounds := int(OS.get_environment("LANDINGS")) if OS.get_environment("LANDINGS") != "" else 5
	var all := []
	var late := []
	var tipped := 0
	var steps := 0
	var from := Time.get_ticks_msec()
	for seats: int in ([4, 6] if OS.get_environment("SEATS") == "" else [int(OS.get_environment("SEATS"))]):
		var m := _room({"players": seats, "open_arena": true, "round_s": 900.0, "final_test_at_s": 899.0})
		var b := _b(m)
		var th: Variant = m.court.things
		var rng := RandomNumberGenerator.new()
		rng.seed = 60 + seats
		for i in rounds:
			printerr("   hall %d, landing %d" % [seats, i])
			for s in seats:                                    # (whole bodies each time)
				m.respawn(s, Vector3(sin(TAU * s / seats), 0, cos(TAU * s / seats)) * 5.5, 0.0)
			th._stage(b, Things.READY, 0.0)
			await Kit.steps(self, 60)
			var a := TAU * rng.randf()
			_off(b, Vector3(sin(a), 0, cos(a)) * 0.93)
			b.due -= Boiler.num("land_s") - 0.35              # (as if it had been up there all the while)
			b._last = th.age_of(b)
			for s in seats:
				a = TAU * (s + rng.randf_range(-0.3, 0.3)) / seats
				if m.protected_until.size() > s:
					m.protected_until[s] = 0.0
				m.wizard(s).f.untouchable = false
				m.wizard(s).f.teleport(b.to_global(b.landing()) + Vector3(sin(a), 0, cos(a)) * rng.randf_range(0.2, 2.35), true)
				m.cams[s].yaw = TAU * rng.randf()
			th.spans.clear()
			var stood := {}
			for tick in 620:
				await Kit.steps(self, 1)
				steps += 1
				for s in seats:
					var f: Fighter = m.wizard(s).f
					var id := f.get_instance_id()
					if th.lost.has(id):
						stood[s] = -1.0
						if m.clock - float(th.lost[id].t0) > 3.41 and not [seats, i, s] in late:
							late.append([seats, i, s])
							print("   late: %s, %s, %s, may stand %s, rung %.2f, blood %.0f, rise %.2f, legs %.2f %.2f, cord %.2f, pelvis %.1f" % [[seats, i, s], th.lost[id].by, f.state, f.can_stand(), f.concussion,
								f.blood, f.rise_t, f.leg_func("L"), f.leg_func("R"), f.cord_legs, f.pelvis_f])
					elif stood.has(s) and stood[s] < 0.0:
						stood[s] = m.clock
					elif stood.has(s) and m.clock - stood[s] < 0.7 and f.state != "stand":
						tipped += 1
						stood.erase(s)
						print("   tipped over again: %s" % [[seats, i, s]])
				if tick > 200 and th.lost.is_empty() and stood.values().all(func(t0): return m.clock - t0 > 0.7):
					break
			all.append_array(th.spans.map(func(r): return float(r.s)))
			b._under.clear()
			t.check(Look.let_through(m).is_empty(), "%s: it lets nobody through any more: %s" % [[seats, i], Look.let_through(m)])
		await Kit.close(self, m)
	all.sort()
	print("   %d steps, %.1f ms each" % [steps, (Time.get_ticks_msec() - from) / float(maxi(1, steps))])
	print("   %d falls: %.2f / %.2f / %.2f s, the longest %s" % [all.size(), all[0], all[all.size() / 2], all[-1], all.slice(-6)])
	t.check(late.is_empty() and all[-1] <= 3.41, "nobody over the limit: %s" % [late])
	t.check(all.size() >= rounds * 2, "enough of them fell: %d" % all.size())
	t.check(tipped <= all.size() / 20, "who is up stays up: %d tipped over" % tipped)


## What made them late: knocked down again in the middle of getting up, at its beginning, half way, or a moment before he
## stands. (Not once he stands: that is a fall of its own, with its own time; who tips over by himself is counted above.)
func test_a_rise_that_starts_again_is_still_in_time() -> void:
	for share: float in [0.05, 0.4, 0.7, 0.95]:
		var m := _room({"players": 2})
		var b := _b(m)
		var th: Variant = m.court.things
		await Kit.steps(self, 40)
		_off(b, Vector3(0, 0, 0.93))
		b.due -= Boiler.num("land_s") - 0.35
		b._last = th.age_of(b)
		var f := m.wizard(0).f
		f.teleport(b.to_global(b.landing()) + Vector3(0.9, 0, 0.3), true)
		m.wizard(1).f.teleport(b.position + Vector3(-6, 0, -3), true)
		for tick in 200:
			if not th.lost.is_empty():
				break
			await Kit.steps(self, 1)
		var t0 := m.clock
		while m.clock - t0 < 3.4 and not (f.state == "rising" and f.rise_t >= share):
			await Kit.steps(self, 1)
		var again := m.clock - t0
		t.eq(f.state, "rising", "he was getting up as he was knocked down again (%.2f s)" % again)
		f.fall(1.4, true)
		while f.state != "stand" and m.clock - t0 < 6.0:
			await Kit.steps(self, 1)
		var up := m.clock - t0
		var lean := rad_to_deg(f.torso.global_basis.y.angle_to(Vector3.UP))
		print("   down again at %.2f s (%.0f%% up): on his feet at %.2f s, %.0f degrees off" % [again, share * 100.0, up, lean])
		await Kit.steps(self, 60)
		t.check(up <= 3.41, "down again at %.2f s (%.0f%% up): on his feet at %.2f s, %.0f degrees off" % [again, share * 100.0, up, lean])
		t.check(f.state == "stand" and f.torso.global_basis.y.angle_to(Vector3.UP) < 0.5, "and he stays there: %s" % f.state)
		await Kit.close(self, m)


func test_the_round_ends_while_it_is_in_the_air() -> void:
	var m := _room({"players": 2, "between_s": 3.0})
	var b := _b(m)
	_off(b, Vector3(0, 0, 0.93))
	await _until(m, 4.6)
	m.wizard(0).f.teleport(b.to_global(b.landing()) + Vector3(0.25, 0, 0.1), true)
	m.wizard(1).f.teleport(b.position + Vector3(-6, 0, -3), true)
	await _until(m, float(Boiler.num("land_s")) - 0.7)
	m.court.rules.time_up()
	var score: Array = m.score.duplicate()
	var blood: float = m.wizard(0).f.blood
	for tick in 60 * 5:
		if m.phase != "over":
			break
		await Kit.steps(self, 1)
		if m.court.things.age_of(b) > float(Boiler.num("land_s")) + 1.4:
			break
	t.check(m.phase == "over" and b.shells[0].standing(), "it came down after the end (%.2f s)" % m.court.things.age_of(b))
	var parts := {}
	for q: VoxelPart in m.wizard(0).f.parts:
		parts[String(q.part_name)] = snappedf(q.global_position.slide(Vector3.UP).distance_to(b.to_global(b.landing())), 0.01)
	print("   how far from its middle: %s" % [parts])
	t.check(not m.court.things._inside(m.wizard(0).f, b.shells[0]), "nobody stands in it: he is %.2f m from its middle, %s" % [m.wizard(0).f.torso.global_position.slide(Vector3.UP).distance_to(b.to_global(b.landing())), m.wizard(0).f.state])
	t.check(m.score == score and m.wizard(0).f.alive and m.wizard(0).f.blood >= blood - 0.01, "and nothing of the round has changed")
	await Kit.close(self, m)


## The last round of a match, and the one match of an open arena: "over" lasts a moment there and then it is "match_over". It comes
## down all the same, its time never runs back, and who was still in the copper is out of it and on his feet.
func test_the_match_ends_while_it_plays() -> void:
	for how: Array in [["match", 0.3], ["match", 5.0], ["open", 0.3], ["open", 6.5]]:
		var open: bool = how[0] == "open"
		var m := _room({"players": 4, "open_arena": true} if open else {"players": 2, "max_rounds": 1})
		var b := _b(m)
		var th: Variant = m.court.things
		var f := m.wizard(1).f
		await Kit.steps(self, 40)
		for w: Wizard in m.court.wizards:
			w.f.teleport(b.position + Vector3(-5.0, 0, -2.5 + 1.6 * w.slot), true)
		f.untouchable = false
		f.teleport(b.position + Vector3(0, 0, 2.2), true)
		await Kit.steps(self, 20)
		Knockback._throw(m.court.knock, f, Vector3(0, 1.2, -7.0), {"P": 0.0, "dv": 7.0, "tier": Knockback.DOWN, "dir": Vector3.FORWARD, "at": f.torso.global_position,
			"blast": false, "tk": true, "school": "telekinesis", "thrower": 0})
		for tick in 200:
			if b.state == Things.ACTIVE:
				break
			await Kit.steps(self, 1)
		await _until(m, how[1])
		if how[1] > 3.4:
			f.teleport(b.to_global(b.landing()) + Vector3(0.3, 0, 0.2), true)
		else:
			t.check(th.held(f), "%s: he is in the copper as it ends" % [how])
		if open:
			m.open_rules._finish(0, "time")
		else:
			m.court.rules.time_up()
		var score: Array = m.score.duplicate()
		var blood: float = f.blood
		var was: float = th.age_of(b)
		var back := 0.0
		var up := -1.0
		while th.age_of(b) < float(Boiler.num("land_s")) + 1.5 and back < 20.0:
			await Kit.steps(self, 1)
			var age: float = th.age_of(b)
			back += maxf(0.0, was - age) + (100.0 if age == was else 0.0)
			was = age
			if up < 0.0 and f.state == "stand" and not th.held(f):
				up = age
		print("   %s: %s at age %.2f, its foot at %.2f m, he %s (up at %.2f), blood %.2f of %.2f" % [how, m.phase, was, b.pot(was).origin.y, f.state, up, f.blood, blood])
		t.check(m.phase == "match_over" and back == 0.0, "%s: its time goes on and never back (%.2f)" % [how, back])
		t.check(b.shells[0].standing() and b.shells[0].global_position.y < 0.0, "%s: it is down, and its solid with it" % [how])
		t.check(not th.held(f) and th.lost.is_empty() and f.state == "stand" and not th._inside(f, b.shells[0]), "%s: he is out of it and stands: %s" % [how, f.state])
		t.check(how[1] > 3.4 or up <= 3.41, "%s: within the limit (%.2f s)" % [how, up])
		t.check(m.score == score and f.alive, "%s: and the result is what it was" % [how])
		await Kit.close(self, m)
