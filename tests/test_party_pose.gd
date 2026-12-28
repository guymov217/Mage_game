extends "res://tests/duel_a_kit.gd"
## Exercise the extra seats on a dedicated lake round and a freshly built
## replica. The host remains the only court allowed to execute spells.

const Kit := preload("res://tests/duel_c_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Frames := preload("res://scripts/duel/duel_frames.gd")
const Commands := preload("res://scripts/duel/duel_commands.gd")
const World := preload("res://scripts/duel/duel_world.gd")


func _party(n: int, local := -1) -> DuelMatch:
	return Kit.start(self, {"mode": "net", "arena": "lake", "party": true, "players": n, "teams": n == 6,
		"open_arena": n == 8,
		"dedicated": local < 0, "replica": local >= 0, "local_slot": maxi(0, local), "seed": 441,
		"round_s": 45.0, "final_test_at_s": 30.0})


func _wire(d: Dictionary) -> Dictionary:
	d.merge({"seq": 5, "phase": "fight", "last": {}, "winner": -2})
	var parts := Frames.split(d)
	if not t.check(parts.size() > 0 and parts.size() <= 12, "same pose budget with extra fighters"):
		return {}
	var r := Frames.new()
	var bad: Dictionary = parts[0].duplicate()
	bad.raw = Frames.MAX_RAW + 1
	t.check(r.accept(bad).is_empty() and r.parts.is_empty(), "reject impossible expansion before assembling")
	var got := {}
	for i in range(parts.size() - 1, -1, -1):
		var bytes := var_to_bytes(parts[i])
		t.check(bytes.size() < 1240, "each packet fits ENet")
		got = r.accept(bytes_to_var(bytes))
		if i > 0:
			t.check(got.is_empty(), "never half a party")
	print("   party pose ", d.fighters.size(), " seats ", var_to_bytes(d).size(), " B in ", parts.size(), " packets")
	t.eq(got, d, "out of order round trip is lossless")
	return got


func test_four_seats_share_one_frame_with_private_ink_and_independent_wound_pages() -> void:
	var m := _party(4)
	var pose := Pose.new()
	m._fight()
	await Kit.steps(self, 40)
	t.check(pose.capture(m, -1).is_empty() and pose.capture(m, 4).is_empty(), "recipient must belong to this party")
	for s in 4:
		var ci: CasterInput = m.inputs[s]
		ci.press(ci.wand_hand())
		for k in 100:
			ci.look(Vector2(1.0 + s * 0.5, sin((k + s) * 0.2) * 3.0))
		ci.caster.preview = {"cost": float(16 + s), "debt": 2.0, "perfect": true}
		m.wizard(s).f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
	m.score = [0, 1, 0, 1]
	var snap := _wire(pose.capture(m, 3))
	if snap.is_empty():
		await Kit.close(self, m)
		return
	t.check(not snap.has("beasts") and not snap.has("arrival"), "no creature channel in short parties")
	for s in 4:
		var f: Dictionary = snap.fighters[s]
		t.eq(f.has("ink"), s == 3, "only local quill estimates")
		t.eq(f.scars.size(), Pose.WOUNDS, "one full wound page")
		t.check(f.has("line") and f.line[3].size() == Pose.POINTS, "four full simultaneous drawing traces")
		t.check(not f.out, "everyone starts in")
	var next := pose.capture(m, 3)
	var seat_two := pose.capture(m, 2)
	t.eq(next.fighters[3].scars.size(), 3, "seat three has the wound tail")
	t.eq(seat_two.fighters[3].scars, snap.fighters[3].scars, "a different recipient starts at the first page")
	m.court.rules.out[m.wizard(1).get_instance_id()] = "left"
	var left := pose.capture(m, 3)
	await Kit.close(self, m)
	m = _party(4, 3)
	pose.freeze(m, 3)
	m.cams[3].yaw = 0.52
	pose.apply(m, snap)
	await Kit.steps(self, 6)
	t.check(m.cams[3].current and is_equal_approx(m.cams[3].yaw, 0.52), "seat three keeps its own camera")
	t.eq(m.score, [0, 1, 0, 1], "full scoreboard")
	t.eq(m.casters[3].preview.get("cost"), 19.0, "seat three sees its own cost")
	for s in 4:
		t.check(m.wizard(s).f.torso.freeze and m.inputs[s].drawing, "all remote bodies frozen and traces visible")
	var bad := left.duplicate(true)
	bad.fighters[3].erase("out")
	pose.apply(m, bad)
	t.check(not m.is_out(1), "a broken last seat does not partly apply the frame")
	pose.apply(m, left)
	t.check(m.is_out(1) and not m.is_out(3), "intact disconnected body marked out by host slot")
	await Kit.close(self, m)


func test_six_simultaneous_traces_and_wounds_reach_the_last_seat() -> void:
	var m := _party(6)
	var pose := Pose.new()
	m._fight()
	await Kit.steps(self, 40)
	for s in 6:
		var ci: CasterInput = m.inputs[s]
		ci.press(ci.wand_hand())
		for k in 100:
			ci.look(Vector2(1.0 + s * 0.3, sin((k + s) * 0.2) * 3.0))
		ci.caster.preview = {"cost": float(16 + s), "debt": 2.0, "perfect": true}
		m.wizard(s).f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
	m.score = [0, 0, 0, 1, 1, 1]
	var snap := _wire(pose.capture(m, 5))
	t.check(pose.capture(m, 6).is_empty(), "no seventh recipient")
	await Kit.close(self, m)
	if snap.is_empty():
		return
	for s in 6:
		var f: Dictionary = snap.fighters[s]
		t.eq(f.has("ink"), s == 5, "only F receives its own quill estimate")
		t.eq(f.scars.size(), Pose.WOUNDS, "each seat gets a full wound page")
		t.check(f.has("line") and f.line[3].size() == Pose.POINTS, "every drawing present")
	m = _party(6, 5)
	pose.freeze(m, 5)
	pose.apply(m, snap)
	await Kit.steps(self, 6)
	t.eq(m.score, [0, 0, 0, 1, 1, 1], "full trios scoreboard")
	t.check(m.cams[5].current and m.casters[5].preview.get("cost") == 21.0, "F keeps its camera and drawing")
	for s in 6:
		t.check(m.wizard(s).f.torso.freeze and m.inputs[s].drawing, "all six traces visible on replica")
	await Kit.close(self, m)


func test_eight_seat_return_rebuilds_only_changed_fighters_and_rejects_stale_lives() -> void:
	var m := _party(8)
	var pose := Pose.new()
	m._fight()
	await Kit.steps(self, 40)
	for s in 8:
		m.wizard(s).f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
		var ci: CasterInput = m.inputs[s]
		ci.press(ci.wand_hand())
		for k in 100:
			ci.look(Vector2(1.0 + s * 0.3, sin((k + s) * 0.2) * 3.0))
	m.wizard(7).f.blood = 41.0
	var before_return := m.wizard(7).f.vitality()
	var wounded := _wire(pose.capture(m, 7))
	t.check(pose.capture(m, 8).is_empty(), "no ninth player")
	m.credit(7, 0)
	m.court.rules._out(m.wizard(7), "ko")
	var out := _wire(pose.capture(m, 7))
	m.respawn(7, m.court.spawns[7].position, 0.3)
	pose.reset_wounds(7)
	var after_return := m.wizard(7).f.vitality()
	var back := _wire(pose.capture(m, 7))
	await Kit.close(self, m)
	if wounded.is_empty() or out.is_empty() or back.is_empty():
		return
	m = _party(8, 7)
	pose.freeze(m, 7)
	var first := m.wizard(0)
	var old := m.wizard(7)
	t.check(pose.apply(m, wounded) and old.f.torso.dead_voxels().size() == Pose.WOUNDS, "old wounds visible")
	t.check(is_equal_approx(old.f.get_meta(&"ord_remote_vitality", -1.0), before_return), "same life has its own reading before all wounds arrive")
	t.check(pose.apply(m, out) and m.is_out(7) and m.return_at[7] > m.clock, "replica sees countdown")
	var bad := back.duplicate(true)
	bad.fighters[7].protected_until = NAN
	t.check(not pose.apply(m, bad) and m.wizard(7) == old, "reject malformed return before replacing")
	t.check(pose.apply(m, back) and not m.is_out(7) and m.life[7] == 1, "H returns in the same round")
	var fresh := m.wizard(7)
	t.check(fresh != old and first == m.wizard(0) and m.score[0] == 1, "replace only H and keep score")
	t.check(fresh.f.torso.dead_voxels().is_empty() and fresh.f.torso.freeze and m.cams[7].current, "whole frozen body and local camera")
	t.check(after_return > before_return and is_equal_approx(fresh.f.get_meta(&"ord_remote_vitality", -1.0), after_return), "new life gets its own vitality")
	t.check(not pose.apply(m, out) and pose.apply(m, back) and m.wizard(7) == fresh, "old and duplicate snapshots cannot reset life")
	t.check(is_equal_approx(fresh.f.get_meta(&"ord_remote_vitality", -1.0), after_return), "the old body's reading cannot return")
	await Kit.close(self, m)


func test_eight_seat_beast_snapshots_are_atomic_and_recover_missed_arrivals_and_departures() -> void:
	var m := _party(8)
	var pose := Pose.new()
	m._fight()
	await Kit.steps(self, 24)
	t.eq(pose.capture(m, 7).get("beasts"), [], "open room starts empty")
	m.clock = Tuning.f("open.creature_every_s") - 1.0
	await Kit.steps(self, 4)
	var warning := _wire(pose.capture(m, 7))
	m.clock = Tuning.f("open.creature_every_s") + 0.1
	await Kit.steps(self, 12)
	# Exercise the wire limit with all eight pens and wound pages in use.
	for s in 8:
		m.wizard(s).f.torso.remove_voxels(range(Pose.WOUNDS + 3), false, false)
		var ci: CasterInput = m.inputs[s]
		ci.press(ci.wand_hand())
		for k in 100:
			ci.look(Vector2(1.0 + s * 0.3, sin((k + s) * 0.2) * 3.0))
	var snap := _wire(pose.capture(m, 7))
	await Kit.close(self, m)
	if warning.is_empty() or snap.is_empty() or not t.check(snap.beasts.size() == 1, "first intruder on wire"):
		return
	var row: Dictionary = snap.beasts[0]
	m = _party(8, 7)
	pose.freeze(m, 7)
	m._fight()
	t.check(pose.apply(m, warning) and not warning.arrival.is_empty() and m.open_rules.beasts.arrival == warning.arrival,
		"remote players see the same entry warning")
	var before := m.clock
	var bad := snap.duplicate(true)
	bad.erase("beasts")
	t.check(not pose.apply(m, bad), "absent creature list cannot clear a previous frame")
	bad = snap.duplicate(true)
	bad.erase("arrival")
	t.check(not pose.apply(m, bad), "absent warning cannot clear a previous frame")
	bad = snap.duplicate(true)
	bad.beasts[0].at = Vector3.INF
	t.check(not pose.apply(m, bad), "non-finite positions refused")
	bad = snap.duplicate(true)
	bad.beasts[0].cid = "unknown"
	t.check(not pose.apply(m, bad), "unknown model refused")
	t.check(m.clock == before and m.wizard(7).f.torso.dead_voxels().is_empty() and m.open_rules.beasts.active.is_empty(),
		"no partial pose on a malformed creature")
	if t.check(pose.apply(m, snap) and m.open_rules.beasts.active.size() == 1, "recover without any spawn event"):
		var a: Creature = m.open_rules.beasts.active[0]
		t.check(m.open_rules.beasts.arrival.is_empty(), "warning cleared after the arrival")
		t.check(a.serial == row.serial and a.cid == row.cid and a.pos().is_equal_approx(row.at), "host species and position")
		t.check(a.torso.freeze and is_instance_valid(a.visual), "visible replica without independent physics")
		t.check(pose.apply(m, snap) and m.open_rules.beasts.active.size() == 1 and m.open_rules.beasts.active[0] == a,
			"repeated snapshots keep one body")
		await Kit.steps(self, 6)
		t.check(a.pos().is_equal_approx(row.at), "no local hunt between packets")
		var gone := snap.duplicate(true)
		gone.beasts.clear()
		t.check(pose.apply(m, gone) and m.open_rules.beasts.active.is_empty(), "an empty list retires stale bodies")
	await Kit.close(self, m)


func test_fourth_seat_commands_and_real_world_cast() -> void:
	var m := _party(4)
	var guest := Commands.new()
	var host := Commands.new()
	var world := World.new()
	world.bind(m, true)
	guest.press(R)
	guest.unpress(R)
	var bow := guest.sample(m.round_i)
	t.check(not host.apply(m, bow, 4) and not host.apply(m, bow, -1), "no invalid seat")
	t.check(host.apply(m, bow, 3) and not host.apply(m, bow, 3), "fourth seat bows exactly once")
	t.eq(m.bowed, [false, false, false, true], "other players unchanged")
	for s in 3:
		m.inputs[s].press(R)
		m.inputs[s].unpress(R)
	await Kit.steps(self, 45)
	t.eq(m.phase, "fight", "four bows start play")
	guest.move(Vector2.RIGHT)
	t.check(host.apply(m, guest.sample(m.round_i), 3), "remote walk")
	t.check(m.inputs[3].move_axis == Vector2.RIGHT and m.inputs[1].move_axis == Vector2.ZERO, "input routed by connection")
	guest.move(Vector2.ZERO)
	var path := stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)})
	t.check(guest.stroke(path), "begin pen")
	for k in 100:
		if not guest.stroke_running():
			break
		t.check(host.apply(m, guest.sample(m.round_i), 3), "seat three motion")
		await Kit.steps(self, 4)
	t.check(m.casters[3].charge != null and m.casters[1].charge == null, "the correct caster received the stroke")
	guest.press(R)
	t.check(host.apply(m, guest.sample(m.round_i), 3), "release")
	var events := world.drain().filter(func(a): return a[0] == "cast")
	t.check(events.size() == 1 and events[0][2] == 3, "real world cast belongs to the fourth seat")
	m.court.rules.out[m.wizard(3).get_instance_id()] = "left"
	t.check(not host.apply(m, guest.sample(m.round_i), 3), "out players cannot keep sending gameplay commands")
	await Kit.close(self, m)
	m = _party(4, 3)
	Pose.new().freeze(m, 3)
	world.bind(m, false)
	t.check(world.apply(bytes_to_var(var_to_bytes(events))) and world._live.size() == 1, "client plays the extra seat's bolt")
	if not events.is_empty():
		events[0][2] = 4
		t.check(not world.apply(events), "no non-member casts")
	await Kit.close(self, m)


func test_three_seats_do_not_admit_a_fourth() -> void:
	var m := _party(3)
	var host := Commands.new()
	var packet := Commands.new().sample(m.round_i)
	t.check(not host.apply(m, packet, 3) and host.apply(m, packet, 2), "three-seat command boundary")
	var pose := Pose.new()
	t.check(pose.capture(m, 3).is_empty(), "no fourth recipient")
	var snap := _wire(pose.capture(m, 2))
	t.check(snap.get("fighters", []).size() == 3, "three-seat wire frame")
	await Kit.close(self, m)


func test_group_ink_keeps_the_host_duration_when_delivery_bunches() -> void:
	var m := _party(4)
	for s in 4:
		m.inputs[s].press(R)
		m.inputs[s].unpress(R)
	await Kit.steps(self, 36)
	var guest := Commands.new()
	var host := Commands.new()
	var path := stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)})
	t.check(guest.stroke(path), "real hand path")
	var delivered := []
	var packets := []
	m.inputs[3].stroke_released.connect(func(st: Stroke, _at: Vector3): delivered.append(st))
	var tick := 0
	while guest.stroke_running() and tick < 24:
		packets.append(guest.sample(m.round_i))
		# Including the ending flick: every third batch arrives alongside
		# two earlier ones. No time or full gesture in the wire format.
		if tick % 3 == 0 or not guest.stroke_running():
			for packet: Dictionary in packets:
				t.check(host.apply(m, packet, 3), "ordered delivery")
			packets.clear()
		tick += 1
		await Kit.steps(self, 4)
	if t.check(delivered.size() == 1, "one release"):
		var received: Stroke = delivered[0]
		t.check(absf(received.duration() - float(tick - 1) / 30.0) < 0.01, "server clock decides duration")
		var same_tick := 0
		for i in range(1, received.size()):
			if received.times[i] <= received.times[i-1]:
				same_tick += 1
		t.eq(same_tick, 0, "no zero-time samples after a network burst")
	t.check(m.casters[3].charge != null, "delayed bolt charges normally")
	await Kit.close(self, m)
