extends Node
## A full open court. Move only the match clock across the quiet gaps;
## real stances, jumps, dashes, coverage, arena hazards and poses stay live.
const Rules := preload("res://scripts/duel/party_rules.gd")
const View := preload("res://scripts/duel/party_view.gd")
const Dance := preload("res://scripts/duel/party_dance.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
var t


func test_only_large_open_rooms_dance_between_phrases_without_moving_any_existing_pulse() -> void:
	for n in [4, 5, 6, 7, 8]:
		var seats := int(n)
		t.check(DuelMatch.Arenas.valid_room(seats, false, true), "real open room")
		if seats >= 6:
			t.check(not DuelMatch.Arenas.valid_room(seats, false, false), "large social rooms have no short bracket")
		var times := []
		var last := -1
		for at in range(4, 480, 4):
			var base := Rules.schedule(1, at, 7, 4, true)
			var hit := Rules.schedule(1, at, 7, seats, true)
			if base.due == 0.0:
				t.check(hit.id == base.id and hit.due == 0.0, "preserve the existing deck and entrances")
			if hit.id == "dance" and hit.due == 0.0:
				var warn := Rules.schedule(1, at - 2.0, 7, seats, true)
				var tail := Rules.schedule(1, at + 0.9, 7, seats, true)
				t.check(warn.id == hit.id and warn.due == 2.0 and warn.index == hit.index and tail.index == hit.index,
					"two seconds of warning and a complete aftermath")
				times.append(at)
			if hit.due == 0.0 and not hit.id.is_empty():
				t.check(hit.index > last, "a unique ordered deadline")
				last = hit.index
		t.eq(times, [48, 96, 144, 192, 288, 336, 384, 432] if seats >= 6 else [],
			"no dance at the minute-four creature gate or the final bell")
		t.check(Rules.schedule(1, 479, 7, seats, true).id != "dance", "no warning for a hop that cannot land")
	for round_i in range(1, 4):
		for seats in range(2, 5):
			t.check(Rules.schedule(round_i, 8, 7, seats, false).id != "dance", "short rounds retain their own half-beat")


func _room(seats: int, replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "arena":"lake", "party":true, "open_arena":true,
		"dedicated":not replica, "replica":replica, "players":seats, "local_slot":3 if replica else 0,
		"probe":true, "seed":7})
	if replica:
		return m
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 120), "the room starts through real bows")
	await Kit.steps(self, 25)
	t.check(m.score.size() == seats and m.round_s() == 480.0, "eight-minute arena accepts all seats")
	# Spread the rows far enough that settling from the bow cannot make
	# a diagonal neighbour closer than the dancer on the same row.
	for slot in seats:
		m.wizard(slot).f.teleport(Vector3(-1.15 if slot % 2 == 0 else 1.15, 0.0, -6.6 + 4.4 * (slot >> 1)), true)
	await Kit.steps(self, 55)
	m.clock = 46.25
	return m


func _at(m: DuelMatch, slot: int) -> Vector3:
	return m.wizard(slot).f.torso.global_position


func test_real_partners_move_once_in_opposite_directions_and_either_can_cancel() -> void:
	var m := await _room(8)
	t.check(Rules.current(m).id == "dance" and Rules.current(m).due == 1.75, "an actual eight-seat warning")
	var paths := Dance.plan(m, true)
	if t.eq(paths.size(), 8, "four mutual pairs on the clear ice"):
		for i in range(0, 8, 2):
			var axis: Vector3 = paths[i]
			var link := (_at(m, i + 1) - _at(m, i)).normalized()
			t.check(axis.dot(Vector3.BACK) > 0.9 and absf(axis.dot(link)) < 0.0001 and axis.is_equal_approx(-paths[i + 1]),
				"partners move tangentially and oppositely")
	var origin := []
	for slot in 8:
		origin.append(_at(m, slot))
	var guard: CasterInput = m.inputs[6]
	guard.press(1 - guard.wand_hand())
	await Kit.steps(self, 8)
	t.check(DuelWard.of(m.wizard(6)).up, "one live Ward declines the invitation")
	m.clock = 47.96
	t.check(m.wizard(2).jump(), "C jumps before the beat")
	t.check(DuelDodge.of(m.wizard(4)).dodge(Vector3.LEFT), "E spends a dash")
	await Kit.steps(self, 96)
	var right := (_at(m, 0) - (origin[0] as Vector3)).dot(Vector3.BACK)
	var left := (_at(m, 1) - (origin[1] as Vector3)).dot(Vector3.FORWARD)
	t.check(minf(left, right) > 0.34 and maxf(left, right) < 2.5 and not m.wizard(0).airborne()
		and not m.wizard(1).airborne(), "both shoes land after one short reciprocal hop %s" % str([right, left]))
	for slot in [3, 5, 7]:
		t.check(_at(m, slot).distance_to(origin[slot]) < 0.25, "no solo step after a cancellation")
	t.eq(m.round_log.filter(func(e): return e.what == "party" and e.id == "dance").size(), 1, "single host verdict")
	for w: Wizard in m.court.wizards:
		t.eq(m.court.rules.voxels_lost(w), 0, "the dance never inflicts a hit")
	await Kit.close(self, m)


func _wall(m: DuelMatch, at: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 3.0, 0.4)
	node.shape = box
	body.add_child(node)
	m.court.add_child(body)
	body.global_position = at
	return body


func test_reciprocal_safety_covers_walls_immunity_departure_and_fresh_returns() -> void:
	var m := await _room(6)
	var lanes := Dance.plan(m, true)
	t.eq(lanes.size(), 6, "three pairs")
	# Feet settle asymmetrically on ice. Block the real route, not the spawn coordinates.
	var screen := _wall(m, _at(m, 0).lerp(_at(m, 1), 0.5))
	var obstacle := _wall(m, _at(m, 2) + (lanes.get(2, Vector3.BACK) as Vector3))
	await Kit.steps(self, 4)
	var clear := Dance.plan(m, true)
	t.check(clear.size() == 2 and clear.has(4) and clear.has(5), "a blocked link and a blocked landing both cancel pairs")
	m.protected_until[4] = m.clock + 1.5
	t.check(Dance.plan(m, true).is_empty(), "newcomer shield")
	m.open_rules._clear_shield(4)
	var f := m.wizard(4).f
	m.court.knock.guard[f.get_instance_id()] = m.court.knock.clock + 0.5
	t.check(Dance.plan(m, true).is_empty(), "post-grip immunity protects both partners")
	m.court.knock.guard.erase(f.get_instance_id())
	t.check(RuneTrap.claim_control(f, 0.45) and Dance.plan(m, true).is_empty(), "no stacked control from a rune")
	screen.queue_free()
	obstacle.queue_free()
	await Kit.steps(self, 3)
	m.open_rules.leave(1)
	var left := Dance.plan(m, true)
	t.check(m.is_out(1) and not left.has(1) and not left.has(0), "no step for a departed wizard or unpaired neighbour")
	for key in ["ranked", "teams", "school_lab", "coop", "cup"]:
		m.opts[key] = true
		t.check(not Dance.enabled(m) and Dance.plan(m, true).is_empty(), "excluded mode " + key)
		m.opts[key] = false
	await Kit.close(self, m)


func _packet(pose: Pose, m: DuelMatch, seq: int) -> Dictionary:
	var frame := pose.capture(m, 3)
	frame.merge({"seq":seq, "phase":"fight", "last":{}, "winner":-2})
	var receiver := Frames.new()
	var got := {}
	for chunk: Dictionary in Frames.split(frame):
		got = receiver.accept(bytes_to_var(var_to_bytes(chunk)))
	t.check(not got.is_empty() and not got.has("dance"), "ordinary packet with no new movement claims")
	return got


func test_late_guest_recovers_the_shoes_from_the_public_poses_and_skips_a_missed_step() -> void:
	var m := await _room(7)
	var pose := Pose.new()
	m.clock = 47.2
	var warn := _packet(pose, m, 16)
	m.clock = 50.4
	var next := _packet(pose, m, 20)
	var next_id: String = Rules.current(m).id
	await Kit.close(self, m)
	m = await _room(7, true)
	pose.freeze(m, 3)
	m._set_phase("fight")
	var view: Variant = View.attach(m)
	t.check(pose.apply(m, warn), "joining during a seven-player warning")
	await Kit.steps(self, 7)
	t.check(view._id == "dance" and view._title.text == Loc.t("Partner waltz") and view._forecast.size() == 6
		and view._glints.count == 6 * 35 and not view._forecast.has(6),
		"two shoes and one arrow for each paired dancer, no stray arrow on the seventh")
	t.check(Dance.plan(m, true).is_empty() and not m.court.has_node("PartyRules"), "a guest cannot apply impulses")
	t.check(pose.apply(m, next), "catch up to the next original beat")
	await Kit.steps(self, 6)
	t.check(view._id == next_id and view._id != "dance" and view._fired < 8, "a skipped dance is never replayed")
	await Kit.close(self, m)
