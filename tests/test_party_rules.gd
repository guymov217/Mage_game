extends Node
## Real duel physics at 120 Hz. No direct invocation of the pulse or physics loop.
const Rules := preload("res://scripts/duel/party_rules.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const SOCIAL := {"party": true, "seed": 27, "round_s": 40.0, "final_test_at_s": 18.0}
var t


func _pulses(m: DuelMatch) -> Array:
	return m.round_log.filter(func(e): return e.what == "party")


func _body(m: DuelMatch, slot: int) -> Vector3:
	return m.wizard(slot).f.torso.global_position


func test_party_cue_is_derived_from_the_round_clock_for_both_seats() -> void:
	var names := ["pull", "launch", "repel"]
	var first := Tuning.f("party.first_s")
	var interval := Tuning.f("party.interval_s")
	var warning := Tuning.f("party.warning_s")
	var after := Tuning.f("party.after_s")
	t.check(first == 4.0 and warning == 2.0 and interval >= 7.0 and interval <= 9.0 and after == 1.0, "clear lead and spacing")
	for r in range(1, 5):
		for i in 6:
			var when := first + i * interval
			var event := Rules.cue(r, when - warning)
			t.check(event.index == i and event.due == warning, "warning precedes the event")
			if i < 3:
				t.eq(event.id, names[(i + r - 1) % 3], "duel opening rotates by round")
			t.check(Rules.cue(r, when).due == 0.0 and Rules.cue(r, when).id == event.id, "warning names actual pulse")
			var tail := Rules.cue(r, when + after * 0.5)
			t.check(tail.index == i and tail.due < 0.0, "brief aftermath")
			var next := Rules.cue(r, when + after)
			t.check(next.index == i + 1 and next.due == interval - after, "next countdown without local state")
	for seats in [2, 3, 4]:
		for match_seed in [1, 2, 7, 10, 31]:
			for r in range(1, 4):
				var order := []
				for i in 6:
					var when := first + i * interval
					var event := Rules.cue(r, when - warning, match_seed, seats)
					t.check(event.id not in order and when < Tuning.f("party.round_s"), "six unique events")
					t.eq(event.id, Rules.cue(r, when, match_seed, seats).id, "spectator and host agree")
					t.eq(event.id in Rules.SURPRISES, i >= 3 if seats == 2 else i % 2 == 1, "party schedule")
					t.check(event.id != "rush" or when <= 36.0, "allow at least nine seconds to spend the mana")
					order.append(event.id)


func test_extra_pulses_rotate_without_colliding_with_creature_entrances() -> void:
	for seats in [2, 3, 4, 8]:
		for match_seed in [2, 7]:
			var received := []
			var beats := [4, 12, 20, 24, 28, 36, 40, 44] if seats == 2 else [4, 12, 16, 20, 28, 32, 36, 44]
			for at in beats:
				var event := Rules.schedule(1, at, match_seed, seats, seats == 8)
				var warning := Rules.schedule(1, at - Tuning.f("party.warning_s"), match_seed, seats, seats == 8)
				t.check(event.index == received.size() and event.due == 0.0 and warning.id == event.id and warning.index == event.index, "full warning and one distinct deadline")
				t.check(event.id not in received, "never the same event twice in one short round")
				received.append(event.id)
			t.check("spark" in received and "quake" in received and "rush" in received, "all original events and both new ones")
			t.check(Rules.schedule(1, 52, match_seed, seats, true).id != received[0], "fresh rotation after 48s")
	var spawn := Tuning.f("open.creature_every_s")
	while spawn < Tuning.f("open.match_s"):
		var start := spawn - Tuning.f("open.creature_warning_s")
		for tick in roundi((spawn + Tuning.f("open.creature_grace_s") - start) * 4):
			var event := Rules.schedule(1, start + tick * 0.25, 7, 8, true)
			t.check(event.id == "" or event.due > Tuning.f("party.warning_s"), "creature enters without a competing pulse")
		spawn += Tuning.f("open.creature_every_s")


func test_party_moves_both_bodies_once_per_pulse_without_automatic_damage() -> void:
	var m := Kit.start(self, SOCIAL)
	if not t.check(m.court.get_node_or_null("PartyRules") != null, "social round attached"):
		await Kit.close(self, m)
		return
	t.check(await Kit.fight(self, m), "bow complete")
	var hz := Engine.physics_ticks_per_second
	var first := Tuning.f("party.first_s")
	var interval := Tuning.f("party.interval_s")
	for i in 3:
		var at := first + i * interval
		await Kit.steps(self, roundi((at - m.clock) * hz) - 2)
		t.eq(_pulses(m).size(), i, "no movement triggered during warning")
		var p0 := _body(m, 0)
		var p1 := _body(m, 1)
		var axis := (p1 - p0).normalized()
		await Kit.steps(self, 5)
		t.eq(_pulses(m).size(), i + 1, "fired at the announced time")
		var highest := Vector2.ZERO
		var airborne := [false, false]
		for k in roundi(hz * 1.5):
			await get_tree().physics_frame
			highest.x = maxf(highest.x, _body(m, 0).y - p0.y)
			highest.y = maxf(highest.y, _body(m, 1).y - p1.y)
			for s in 2:
				airborne[s] = airborne[s] or m.wizard(s).airborne()
		var d0 := _body(m, 0) - p0
		var d1 := _body(m, 1) - p1
		var inward := Vector2(d0.dot(axis), d1.dot(-axis))
		print("   party %s @ %.2f s, inward m %s, apex m %s" % [Rules.cue(1, at).id, at, inward, highest])
		match i:
			0:
				t.check(inward.x > 0.85 and inward.y > 0.85 and maxf(inward.x, inward.y) < 3.0, "both pulled visibly")
			1:
				t.check(airborne[0] and airborne[1] and minf(highest.x, highest.y) > 0.45 and maxf(highest.x, highest.y) < 2.0, "both launched")
				t.check(absf(d0.y) < 0.2 and absf(d1.y) < 0.2 and not m.wizard(0).airborne() and not m.wizard(1).airborne(), "both land under gravity")
			2:
				t.check(m.final_test() and maxf(inward.x, inward.y) < -0.75 and minf(inward.x, inward.y) > -3.0, "bounded repulsion continues in final test")
		t.eq(_pulses(m).size(), i + 1, "afterglow never fires twice")
		for s in 2:
			t.check(m.wizard(s).f.alive and m.wizard(s).f.state == "stand", "still able to play")
			t.eq(m.court.rules.voxels_lost(m.wizard(s)), 0, "no automatic injury")
	await Kit.close(self, m)


func test_party_host_uses_real_lateral_axis_and_resets_at_the_next_bow() -> void:
	var opts := SOCIAL.duplicate()
	opts.merge({"mode": "net", "dedicated": true, "probe": true, "clear_lane": true})
	var m := Kit.start(self, opts)
	var first := Tuning.f("party.first_s")
	m.clock = first
	await Kit.steps(self, 35)
	t.check(m.phase == "bow" and _pulses(m).is_empty(), "reaching due time cannot shake a bow")
	t.check(await Kit.fight(self, m), "both players bowed")
	var a := _body(m, 0)
	var b := _body(m, 1)
	m.clock = first - 0.1
	await Kit.steps(self, 108)
	t.check(_body(m, 0).z < a.z - 0.8 and _body(m, 1).z > b.z + 0.8, "both approach along world z")
	await m._next_round()
	t.check(await Kit.fight(self, m), "second bow")
	await Kit.steps(self, 60)
	var base := _body(m, 0).y
	m.clock = first - 0.1
	var height := 0.0
	for step in 90:
		await get_tree().physics_frame
		height = maxf(height, _body(m, 0).y - base)
	print("   party lane second round launch %.3f m, log %s" % [height, _pulses(m)])
	t.check(_pulses(m).size() == 2 and _pulses(m)[1].id == "launch" and height > 0.45, "round two opens with a launch")
	m.phase = "over"
	m.clock = first + Tuning.f("party.interval_s")
	await Kit.steps(self, 4)
	t.eq(_pulses(m).size(), 2, "no pulse after the result")
	await Kit.close(self, m)


func test_party_absent_from_competitive_ordinary_and_replica_simulations() -> void:
	for patch in [{"ranked": true}, {"party": false}, {"mode": "net", "replica": true, "local_slot": 1}]:
		var opts := SOCIAL.duplicate()
		opts.merge(patch, true)
		var m := Kit.start(self, opts)
		t.check(Rules.attach(m) == null and m.court.get_node_or_null("PartyRules") == null, "no local authority " + str(patch))
		t.check(await Kit.fight(self, m), "two bows")
		await Kit.steps(self, 45)
		var before := _body(m, 0).distance_to(_body(m, 1))
		m.clock = Tuning.f("party.first_s") - 0.1
		await Kit.steps(self, 100)
		var after := _body(m, 0).distance_to(_body(m, 1))
		t.check(_pulses(m).is_empty() and absf(after - before) < 0.25, "no second or unauthorised physical pulse")
		await Kit.close(self, m)
