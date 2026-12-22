extends Node
## One reflected spark, from a standing Ward in the deciding casual round.
## Move the clock near the deadline. Real physics still raises every pane,
## resolves cover, dodges and the single bounded push, and sends the pose.
const Rules := preload("res://scripts/duel/party_rules.gd")
const View := preload("res://scripts/duel/party_view.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
const LANES := [Vector3.ZERO, Vector3(3.5, 0, 0), Vector3(-6, 0, 0), Vector3(0, 0, 4.0)]
var t


func _third(replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "arena":"lake", "party":true, "players":4,
		"dedicated":not replica, "replica":replica, "local_slot":3 if replica else 0,
		"probe":true, "seed":2, "round_s":45.0, "final_test_at_s":30.0})
	await m._next_round()
	await m._next_round()
	t.eq(m.round_i, 3, "third court")
	if replica:
		return m
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 30), "bow before the deciding round")
	for i in LANES.size():
		m.wizard(i).f.teleport(LANES[i], true)
	await Kit.steps(self, 60)
	m.clock = 6.25
	var cue := Rules.current(m)
	t.check(cue.id == "rebound" and cue.get("holder", -1) == 0 and is_equal_approx(cue.due, 1.75),
		"the new pulse is announced before Wards are sealed")
	return m


func _at(m: DuelMatch, slot: int) -> Vector3:
	return m.wizard(slot).f.torso.global_position


func _guard(m: DuelMatch, slot: int, inward := true) -> void:
	var to := _at(m, 0) - _at(m, slot)
	m.cams[slot].yaw = atan2(to.x, to.z) + (0.0 if inward else PI)
	var ci: CasterInput = m.inputs[slot]
	ci.press(1 - ci.wand_hand())


func _returns(m: DuelMatch) -> Array:
	return m.round_log.filter(func(e): return e.what == "spark_return")


func test_two_correct_wards_send_one_hop_back_and_a_reversed_ward_fails() -> void:
	var m := await _third()
	_guard(m, 1)
	_guard(m, 2)
	_guard(m, 3, false)
	await Kit.steps(self, 12)
	for i in [1, 2, 3]:
		t.check(DuelWard.of(m.wizard(i)).up, "live Ward %d" % i)
	var plan := Rules.rebound_plan(m, 0)
	t.check(plan.sender == 1 and plan.guards.size() == 2 and plan.arrows.has(0)
		and plan.arrows.has(3) and plan.arrows.size() == 2, "only the closest valid return pushes the carrier")
	var start := [_at(m, 0), _at(m, 1), _at(m, 2), _at(m, 3)]
	m.clock = 7.94
	await Kit.steps(self, 100)
	var result := _returns(m)
	t.check(result.size() == 1 and result[0].guards == 2 and result[0].slot == 1 and not result[0].dodged,
		"one return, always from the closest guarded player")
	var back := (_at(m, 0) - (start[0] as Vector3)).dot(Vector3.LEFT)
	var away := (_at(m, 3) - (start[3] as Vector3)).dot(Vector3.BACK)
	print("   returned spark back=", back, " unguarded=", away)
	t.check(back > 0.45 and back < 3.0 and not m.wizard(0).airborne(), "A lands after a single short hop away from B")
	t.check(away > 0.4 and away < 3.0, "D showed the wrong side of the Ward")
	for i in [1, 2]:
		t.check(_at(m, i).distance_to(start[i]) < 0.25 and DuelWard.of(m.wizard(i)).strikes.is_empty(),
			"both aligned guards remain in place at no Ward cost")
	for w: Wizard in m.court.wizards:
		t.eq(m.court.rules.voxels_lost(w), 0, "no automatic injury")
	await Kit.close(self, m)


func test_cover_blocks_the_nearest_lane_and_both_outbound_and_returning_sparks_are_dodgeable() -> void:
	var m := await _third()
	_guard(m, 1)
	_guard(m, 2)
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.45, 4.0, 4.0)
	node.shape = box
	wall.add_child(node)
	m.court.add_child(wall)
	wall.global_position = Vector3(1.75, 1.7, 0.0)
	await Kit.steps(self, 9)
	var plan := Rules.rebound_plan(m, 0)
	t.check(not plan.guards.has(1) and not plan.arrows.has(1) and plan.sender == 2,
		"the wall cuts the route in either direction")
	m.clock = 7.96
	t.check(DuelDodge.of(m.wizard(0)).dodge(Vector3.FORWARD), "carrier dashes")
	t.check(DuelDodge.of(m.wizard(3)).dodge(Vector3.RIGHT), "unprotected wizard dashes")
	await Kit.steps(self, 16)
	var result := _returns(m)
	t.check(result.size() == 1 and result[0].slot == 2 and result[0].dodged, "C returned it, A timed the dash")
	for i in [0, 3]:
		t.check(m.round_log.any(func(e): return e.what == "pulse_dodged" and e.slot == i),
			"no reaction on dodging seat %d" % i)
	await Kit.close(self, m)


func _packet(pose: Pose, m: DuelMatch, seq: int) -> Dictionary:
	var frame := pose.capture(m, 3)
	frame.merge({"seq":seq, "phase":"fight", "last":{}, "winner":-2})
	var receiver := Frames.new()
	var got := {}
	for chunk: Dictionary in Frames.split(frame):
		got = receiver.accept(bytes_to_var(var_to_bytes(chunk)))
	t.check(not got.is_empty() and not got.has("rebound"), "no additional network fields")
	return got


func test_a_missed_announcement_rebuilds_from_the_ward_and_yaw_and_never_replays_a_bounce() -> void:
	var pose := Pose.new()
	var m := await _third()
	_guard(m, 1)
	await Kit.steps(self, 7)
	m.clock = 7.2
	var warn := _packet(pose, m, 16)
	m.court.rules._out(m.wizard(0), "left")
	t.eq(Rules.current(m).holder, 1, "another live carrier inherits the warning after departure")
	var reassigned := _packet(pose, m, 17)
	m.clock = 10.4
	var next := _packet(pose, m, 30)
	var next_id: String = Rules.current(m).id
	await Kit.close(self, m)
	m = await _third(true)
	pose.freeze(m, 3)
	m._set_phase("fight")
	var view: Variant = View.attach(m)
	t.check(pose.apply(m, warn), "guest gets the current warning")
	await Kit.steps(self, 6)
	t.check(view._id == "rebound" and view._holder == 0 and view._title.text == Loc.t("Boomerang spark")
		and view._glints.count >= 60 and view._forecast.get("sender", -1) == 1,
		"the visible winged spark and the front guard reconstruct without a local roll")
	t.check(pose.apply(m, reassigned), "the old carrier left")
	await Kit.steps(self, 5)
	t.eq(view._holder, 1, "the star follows the living player on the guest")
	t.check(pose.apply(m, next), "guest skips the impact frame")
	await Kit.steps(self, 5)
	t.check(view._id == next_id and view._fired < 1 and not m.court.has_node("PartyRules"),
		"no stale return, no guest physics")
	await Kit.close(self, m)
