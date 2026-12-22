extends "res://tests/duel_a_kit.gd"
## A real Telekinesis gesture and physical projectile, then the same
## counter across the host's third gate and a spectator's full state.
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Bell := preload("res://scripts/duel/coop_bell.gd")
const View := preload("res://scripts/duel/coop_view.gd")


func _room(seats: int, tier: int, replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net" if seats > 1 else "coop", "arena":"courtyard",
		"coop":true, "difficulty":tier, "players":seats, "probe":true, "clear_lane":true,
		"dedicated":seats > 1 and not replica, "replica":replica, "seed":16})
	m._fight()
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self, 42)
	return m


func _aisle(m: DuelMatch, depth := 4.2, spacing := -1.6) -> void:
	for i in m.score.size():
		m.wizard(i).f.teleport(Vector3(6.0 + spacing * i, 0.0, depth), true)
		m.cams[i].yaw = PI
	await Kit.steps(self, 18)


# In the isolated exercises only, stage an otherwise empty wave.
func _stage(m: DuelMatch, wave := 3, depth := 4.2) -> Creature:
	# Keep the wand clear of the south lectern at z=7.3. Adjust the
	# bell's position to set the exact horizontal separation instead.
	await _aisle(m, 4.2)
	var r: Variant = m.coop_rules
	r.stage = "battle"
	r.wave = wave
	r.cleared = wave - 1
	r._sent = r._ends[wave]
	m.score.fill(wave - 1)
	var serial: int = r._plan.find(Bell.ID, r._ends[wave - 1]) + 1
	return r.beasts._spawn(serial, Bell.ID, Vector3(6.0, 2.75, 4.2 - depth), 0.0, false)


func _bolt(symbol := "C") -> Stroke:
	return stroke(symbol, "bolt", 0.25, 0.0, 12, {"speed":1.2})


func _warn(m: DuelMatch, a: Creature) -> void:
	a.next_attack = m.clock
	await Kit.steps(self, 3)
	t.check(Bell.window(a.memory, m.clock) > 0.0 and a.telegraph > 0.0, "ordinary pressure tell")


func _shell(a: Creature) -> Vector3:
	return Bell.waist(a)


func test_solo_c_gesture_stops_one_real_shockwave_and_the_next_tell_is_complete() -> void:
	var m := await _room(1, 1)
	var a := await _stage(m)
	var s := a.memory
	var cs: Caster = m.casters[0]
	await draw(m.court, _bolt())
	var ev := cs.last_event
	if not t.check(cs.charge != null and ev != null and ev.spec.subject == Bell.SCHOOL
			and ev.mana_before > ev.mana_after, "ordinary kit, clean paid C held ready"):
		await Kit.close(self, m)
		return
	await _warn(m, a)
	var deadline := float(s.warn_until)
	t.check(Bell.window(s, deadline) == 0.0, "a simultaneous late arrival cannot undo the ring")
	var hands := []
	Bell.draw(hands, a, a.pos() + Vector3.BACK * 12, m.clock)
	t.check(hands.size() == 48 and (hands[0][0] as Vector3).distance_to(hands[24][0]) > 2.4,
		"two distinct open hands at twelve metres")
	var paid: float = cs.pool.mana
	t.check(cs.fire({"point":_shell(a)}) and not s.has("grip_age") and is_equal_approx(cs.pool.mana, paid),
		"no automatic success or refund on release")
	await Kit.steps(self, 70)
	if not t.check(s.has("grip_age") and a.stagger > 0.0 and s.warn_until == 0.0 and a.telegraph == 0.0,
			"a direct hit actually held the pendulum"):
		await Kit.close(self, m)
		return
	var caught := float(s.grip_age)
	var wake := a.next_attack
	t.check(is_equal_approx(caught + 3.0, a.age + a.stagger) and wake > deadline, "three seconds from physical contact")
	var shut := []
	Bell.draw(shut, a, a.pos() + Vector3.FORWARD * 12, m.clock)
	t.check(shut.size() == 48 and (shut[0][0] as Vector3).distance_to(shut[24][0]) < 1.1, "closed grip under the lip")
	await Kit.steps(self, 100)
	var later := []
	Bell.draw(later, a, a.pos() + Vector3.BACK * 12, m.clock)
	t.check(later.size() == 46 and m.clock > deadline and s.impact_time < 0.0, "one spent stud on each wrist, no pressure at the old deadline")
	for i in 360:
		if s.warn_until > m.clock:
			break
		await Kit.steps(self, 1)
	t.check(s.started >= wake - 0.0001 and is_equal_approx(float(s.warn_until) - float(s.started), a.cfg.windup)
		and Bell.window(s, m.clock) == 0.0, "full new warning after release, no chain grip")
	await Kit.steps(self, 120)
	t.check(s.impact_time >= wake and m.round_log.filter(func(e): return e.what == "bell_grip").size() == 1,
		"pressure returns on schedule")
	await Kit.close(self, m)


func test_hard_four_seat_finale_leaves_time_for_a_ready_bolt_at_full_reach() -> void:
	# Four players on hard add a bell to the boss roster in wave 10.
	# This is the shortest possible tell among every team size and wave.
	var m := await _room(4, 3)
	var a := await _stage(m, 10, 7.9)
	var s := a.memory
	var gap := (a.pos() - m.wizard(0).f.torso.global_position).slide(Vector3.UP).length()
	t.check(gap > 7.75 and gap <= 8.0, "at the outer edge of the pressure radius")
	t.check(is_equal_approx(a.next_attack + float(a.cfg.windup) - m.clock,
		Tuning.f("open.creature_grace_s") + float(s.original_tell)), "earlier warning, same first pressure deadline")
	var cs: Caster = m.casters[0]
	cs._on_released(_bolt(), _shell(a))
	await _warn(m, a)
	var end := float(s.warn_until)
	var angle := a.torso.global_rotation.y
	await Kit.steps(self, 36) # 0.30 s reaction including delivery.
	t.check(absf(angle_difference(angle, a.torso.global_rotation.y)) < 0.18, "the overhead yoke does not spin during the warning")
	t.check(cs.fire({"point":_shell(a)}) and m.clock >= float(s.started) + 0.3, "deliberate reaction, no instant answer")
	for k in 115:
		if m.clock >= end or s.has("grip_age"):
			break
		await Kit.steps(self, 1)
	t.check(s.has("grip_age") and m.clock < end and is_equal_approx(a.cfg.windup, s.original_tell),
		"prepared C arrives before even the shortest deadline, ordinary future tell restored")
	await Kit.close(self, m)


func test_new_wall_and_wrong_school_cannot_claim_the_warning() -> void:
	for blocked: bool in [true, false]:
		var m := await _room(4, 3)
		var a := await _stage(m)
		var cs: Caster = m.casters[0]
		cs._on_released(_bolt("C" if blocked else "wave"), _shell(a))
		if blocked:
			var wall := StaticBody3D.new()
			wall.collision_layer = VoxelPart.LAYER_WORLD
			var node := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(2.35, 5.0, 0.3)
			node.shape = box
			wall.add_child(node)
			m.court.add_child(wall)
			wall.global_position = Vector3(6.0, 2.0, 2.0)
			await Kit.steps(self, 4)
		# The bell has a free line to the third player around the screen.
		await _warn(m, a)
		t.check(cs.fire({"point":_shell(a)}), "paid shot")
		await Kit.steps(self, 60)
		t.check(not a.memory.has("grip_age") and m.coop_rules.beasts._bell_shots.is_empty(),
			"only a clean C hitting the bronze can spend the grip")
		await Kit.close(self, m)


func test_the_third_gate_recovers_an_ally_grip_on_the_guest_without_a_second_hit() -> void:
	var m := await _room(2, 2)
	var a: Creature
	for i in 500:
		Fast.accelerate(m)
		if m.coop_rules.wave == 3 and not m.coop_rules.beasts.active.is_empty():
			a = m.coop_rules.beasts.active[0]
			break
		Fast.defeat(m)
		await Kit.steps(self, 1)
	if not t.check(a != null and a.cid == Bell.ID, "real third gate"):
		await Kit.close(self, m)
		return
	# Reframe the real bell in a clear aisle before the next gate opens.
	a.home = Vector3(6.0, 2.75, 0.0)
	a.set_pose(Transform3D(Basis.IDENTITY, a.home))
	# Shoot from the right. The velvet pennant on the left shields
	# the bronze from that angle. It must not count as a clapper hit.
	await _aisle(m, 4.2, 1.6)
	var pose := Pose.new()
	var cs: Caster = m.casters[1]
	cs._on_released(_bolt(), _shell(a))
	await _warn(m, a)
	var open := pose.capture(m, 0)
	t.check(not open.beasts[0].has("grip_age") and a.memory.target_slot == 0, "the nearer partner is threatened")
	t.check(cs.fire({"point":_shell(a)}), "the farther ally takes the shot")
	await Kit.steps(self, 65)
	var caught := pose.capture(m, 0)
	t.check(pose.valid_beasts(m, caught), "valid host snapshot")
	t.check(m.round_log.any(func(e): return e.what == "bell_grip" and e.slot == 1), "ally grip receipt")
	if not t.check(caught.beasts[0].has("grip_age"), "ally intercepted the ring"):
		await Kit.close(self, m)
		return
	var stamp: float = caught.beasts[0].grip_age
	await Kit.close(self, m)
	var peer := await _room(2, 2, true)
	pose.freeze(peer)
	for bad in [-1.0, "1.0", NAN, INF, float(caught.beasts[0].age) + 0.01]:
		var broken := caught.duplicate(true)
		broken.beasts[0].grip_age = bad
		t.check(not pose.apply(peer, broken) and peer.coop_rules.cleared == 0, "reject invalid age before mutation")
	if t.check(pose.apply(peer, open), "recover the gate and tell"):
		var copy: Creature = peer.coop_rules.beasts.active[0]
		var view: Variant = View.attach(peer)
		view._process(0.0)
		t.check(view._countdown > 0 and view._question == Bell.SCHOOL and not view._hint.is_empty(),
			"the guest sees C and the live timer")
		t.check(pose.apply(peer, bytes_to_var(var_to_bytes(caught))) and copy.memory.get("grip_age") == stamp
			and copy.stagger > 0.0 and copy.telegraph == 0.0, "only the host's hold and clock are restored")
		view._process(0.0)
		t.check(view._countdown == 0 and view._hint.is_empty() and peer.coop_rules.beasts._bell_shots.is_empty(),
			"no stale prompt, local receipt or repeated grip")
	await Kit.close(self, peer)
