extends Node
## The extra short-party beat is reconstructed from the existing clock,
## round and aim. The receiver never simulates an extra impulse.
const Rules := preload("res://scripts/duel/party_rules.gd")
const View := preload("res://scripts/duel/party_view.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
var t


func test_round_two_adds_one_half_beat_and_keeps_every_other_deadline() -> void:
	for seats in [2, 3, 4]:
		for round_i in [1, 2, 3]:
			var times := [4, 12, 20, 24, 28, 36, 40, 44] if seats == 2 else [4, 12, 16, 20, 28, 32, 36, 44]
			if round_i in [2, 3]:
				times.insert(1, 8)
			for index in times.size():
				var at: int = times[index]
				var hit := Rules.schedule(round_i, at, 31, seats, false)
				var warn := Rules.schedule(round_i, at - 2.0, 31, seats, false)
				var tail := Rules.schedule(round_i, at + 0.75, 31, seats, false)
				t.check(hit.index == index and hit.due == 0.0 and (hit.id == "crab") == (round_i == 2 and at == 8)
						and (hit.id == "rebound") == (round_i == 3 and at == 8), "one ordered deadline")
				t.check(warn.id == hit.id and warn.index == index and warn.due == 2.0
						and tail.index == index and tail.id == hit.id and tail.due < 0, "full warning and afterglow")
				if at != 8:
					var original := Rules.schedule(round_i, at, 31, seats, true)
					t.eq(hit.id, original.id, "the same original event at " + str(at))
			t.check(Rules.schedule(round_i, 8, 31, 4, true).id not in ["crab", "rebound"], "no shift in open matches")


func _second(replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "arena":"lake", "party":true, "players":4,
			"dedicated":not replica, "replica":replica, "local_slot":3 if replica else 0,
			"probe":true, "seed":31, "round_s":45.0, "final_test_at_s":30.0})
	await m._next_round()
	t.eq(m.round_i, 2, "new court")
	if not replica:
		for ci: CasterInput in m.inputs:
			ci.press(ci.wand_hand())
			ci.unpress(ci.wand_hand())
		t.check(await Kit.wait_phase(self, m, "fight", 30), "all seats bowed")
		await Kit.steps(self, 55)
	return m


func test_turn_to_steer_jump_or_dash_to_escape_the_crab() -> void:
	var m := await _second()
	m.clock = 6.1
	t.eq(Rules.current(m).id, "crab", "warning before movement")
	var forward := Rules.facing(m, 0)
	m.cams[0].yaw += PI * 0.5
	await Kit.steps(self, 4)
	var side := Rules.facing(m, 0).cross(Vector3.UP)
	t.check(side.dot(forward) > 0.99, "turning steers the sideways hop")
	m.clock = 7.94
	m.court.rules._out(m.wizard(3), "left")
	var start := m.wizard(0).f.torso.global_position
	var jumper := m.wizard(1).f.torso.global_position
	var jump_side := Rules.facing(m, 1).cross(Vector3.UP)
	t.check(m.wizard(1).jump(), "B jumps over the claws")
	t.check(DuelDodge.of(m.wizard(2)).dodge(Rules.facing(m, 2)), "C dashes")
	await Kit.steps(self, 100)
	var distance := (m.wizard(0).f.torso.global_position - start).dot(side)
	var skipped := (m.wizard(1).f.torso.global_position - jumper).dot(jump_side)
	print("   crab travel=", distance, " jumped displacement=", skipped)
	t.check(distance > 0.5 and distance < 3.0 and not m.wizard(0).airborne(), "A lands after a visible short hop")
	t.eq(m.court.rules.voxels_lost(m.wizard(0)), 0, "no direct injury")
	t.check(absf(skipped) < 0.3 and m.round_log.any(func(e): return e.what == "pulse_jumped" and e.slot == 1), "B escapes")
	t.check(m.round_log.any(func(e): return e.what == "pulse_dodged" and e.slot == 2) and m.is_out(3), "C escapes and D stays out")
	t.eq(m.round_log.filter(func(e): return e.what == "party" and e.id == "crab").size(), 1, "one impulse during afterglow")
	await Kit.close(self, m)


func _packet(pose: Pose, m: DuelMatch, seq: int) -> Dictionary:
	var d := pose.capture(m, 3)
	d.merge({"seq":seq, "phase":"fight", "last":{}, "winner":-2})
	var receiver := Frames.new()
	var got := {}
	for p: Dictionary in Frames.split(d):
		got = receiver.accept(bytes_to_var(var_to_bytes(p)))
	t.check(not got.is_empty() and not got.has("crab"), "ordinary complete pose")
	return got


func test_replica_shows_the_turn_and_skips_a_missed_afterglow() -> void:
	var m := await _second()
	var pose := Pose.new()
	m.clock = 7.15
	m.cams[0].yaw = 0.92
	var forward := Rules.facing(m, 0)
	var warn := _packet(pose, m, 15)
	m.clock = 10.4
	var next := _packet(pose, m, 27)
	var next_id: String = Rules.current(m).id
	await Kit.close(self, m)
	m = await _second(true)
	pose.freeze(m, 3)
	m._set_phase("fight")
	var view: Variant = View.attach(m)
	t.check(pose.apply(m, warn), "late warning delivered")
	await Kit.steps(self, 5)
	t.check(view._id == "crab" and view._title.text == Loc.t("Crab shuffle")
			and view._hint.text == Loc.t("Jump or dash"), "guest sees the warning")
	t.check(view._directions.size() == 4 and view._directions[0].is_equal_approx(forward)
			and view._glints.count > 4 * 40, "remote aim and visible claws")
	t.check(pose.apply(m, next), "skip straight to next countdown")
	await Kit.steps(self, 5)
	t.check(view._id == next_id and view._warned == 2 and view._fired < 1, "no delayed impact")
	t.check(not m.court.has_node("PartyRules"), "never apply force on the guest")
	await Kit.close(self, m)
