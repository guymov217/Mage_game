extends Node
## Courtyard co-op regression. No peers, accounts or live input.
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Marks := preload("res://scripts/duel/beast_marks.gd")
const MOTHER := "moth_mother"
const DT := 1.0 / 120.0
var t


func _room(replica := false) -> DuelMatch:
	var m := Kit.start(self, {"mode":"net", "arena":"courtyard", "coop":true, "difficulty":2,
		"players":4, "dedicated":not replica, "replica":replica, "seed":16, "probe":true})
	m._fight()
	await Kit.steps(self, 10)
	return m


func test_four_at_rest_clear_all_gates_and_guest_sees_the_same_mother() -> void:
	# Original failure: after the normal first return, 45 enemies gone,
	# no active body or pending portal, endlessly retrying serial 46.
	var host := await _room()
	var rules: Variant = host.coop_rules
	var b: Beasts = rules.beasts
	var pose := Pose.new()
	var gate := {}
	var body := {}
	var returned := false
	host.court.rules._out(host.wizard(0), "ko")
	for step in 520:
		if not returned and rules.cleared == 1 and not host.is_out(0):
			returned = true
			host.inputs[0].move_axis = Vector2.RIGHT
			await Kit.steps(self, 14)
			host.inputs[0].move_axis = Vector2.ZERO
		if b.arrival.get("cid") == MOTHER and gate.is_empty():
			gate = pose.capture(host)
		if rules.wave == 10 and body.is_empty() and not b.active.is_empty() and b.active[0].cid == MOTHER:
			body = pose.capture(host)
		if host.decided:
			break
		Fast.accelerate(host)
		Fast.defeat(host)
		await Kit.steps(self, 1)
	t.check(returned and host.life[0] == 1, "ordinary knockout and one return before the finale")
	t.check(host.decided and rules.cleared == 10 and rules.stage == "won" and host.score == [10,10,10,10], "all four clear the tenth wave")
	await Kit.close(self, host)
	if not t.check(not gate.is_empty() and not body.is_empty(), "Mother actually announced and spawned"):
		return
	var guest := await _room(true)
	pose.freeze(guest)
	var replica: Beasts = guest.coop_rules.beasts
	if t.check(pose.apply(guest, gate), "pre-spawn pose survives a late join"):
		var marks := Marks.new()
		guest.court.add_child(marks)
		marks.present(replica.upcoming(), replica.active, guest.clock)
		t.check(replica.active.is_empty() and replica.upcoming() == gate.arrival and gate.arrival.at.y == 0.0 \
			and not gate.arrival.has("lift") and marks.visible and marks.count > 0, "same ground portal without a speculative height")
	if t.check(pose.apply(guest, body) and not replica.active.is_empty(), "apply the actual arrival pose"):
		var a: Creature = replica.active[0]
		t.check(a.cid == MOTHER and a.serial == gate.arrival.serial and a.torso.freeze \
			and a.pos().is_equal_approx(body.beasts[0].at) and replica.upcoming().get("cid") != MOTHER,
			"guest uses the authoritative 3D position and consumes the portal")
	await Kit.close(self, guest)


func _block(m: DuelMatch, at: Vector3, span: Vector3) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = span
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = at
	return wall


func test_blocked_air_column_retries_without_consuming_a_slot_or_skipping_the_tell() -> void:
	var m := await _room()
	m.set_physics_process(false)
	var rules: Variant = m.coop_rules
	var b: Beasts = rules.beasts
	rules.wave = 10
	rules.stage = "battle"
	rules.cleared = 9
	rules._sent = rules._ends[9]
	m.score.fill(9)
	var serial: int = rules._sent + 1
	# This slab blocks both ordinary rig volumes and every upper stem.
	var roof := _block(m, Vector3.UP * 4, Vector3(24,0.2,24))
	await Kit.steps(self, 2)
	rules.tick(DT)
	t.check(b._retry > m.clock and b.arrival.is_empty() and b.active.is_empty() and b._reserve.is_empty() \
		and rules._sent == serial - 1, "fully blocked arena retains the serial and bounded retry")
	roof.queue_free()
	await Kit.steps(self, 2)
	rules.tick(DT)
	t.check(b.arrival.is_empty(), "no hot loop before retry time")
	m.clock = b._retry + DT
	rules.tick(DT)
	if not t.check(b.arrival.get("serial") == serial and b._lift > Tuning.f("open.bell_loft_m"), "retry opens a high gate for the same Mother"):
		await Kit.close(self, m)
		return
	var pad: Vector3 = b.arrival.at
	var centre := pad + Vector3.UP * b._lift
	var size: Vector3 = CreatureDirector._art[MOTHER]
	t.check(m.court._return_bounds().grow(-b._gate_radius(MOTHER)).has_point(Vector2(pad.x, pad.z)) \
		and centre.y + size.y * 0.5 < m.court.ward.lid and centre.y - size.y * 0.5 > 4.5 \
		and b._clear_of_players(pad, Tuning.f("open.creature_gap_m")) and b._fits(centre), "entire rotated rig fits inside the ward")
	# Between the ordinary return clearance and the lower edge of the
	# upper rig. Only the portal's air column can catch this fresh wall.
	var wall := _block(m, pad + Vector3.UP * 3.3, Vector3.ONE)
	await Kit.steps(self, 2)
	t.check(m.court.safe_return(pad) and b._fits(centre) and not b._portal_clear(MOTHER, pad), "a new obstacle interrupts just the stem")
	b._open_gate(Beasts.BOSS_GATE_S)
	if not t.check(b.active.is_empty() and b.arrival.get("serial") == serial and b.arrival.at != pad \
			and b.arrival.due == Beasts.BOSS_GATE_S and b._reserve.size() == 1, "relocated gate repeats the complete boss countdown"):
		await Kit.close(self, m)
		return
	wall.queue_free()
	await Kit.steps(self, 2)
	b._open_gate(Beasts.BOSS_GATE_S - DT)
	t.check(b.active.is_empty(), "no early spawn")
	m.clock += Beasts.BOSS_GATE_S
	b._open_gate(2.0 * DT)
	if not t.check(b.active.size() == 1 and b.arrival.is_empty() and b._reserve.is_empty(), "one real boss, no duplicate"):
		await Kit.close(self, m)
		return
	var a: Creature = b.active[0]
	var start := a.pos()
	# Keep seat A under spawn protection. Use the unmodified movement,
	# target selection, full warning, fresh line of sight and impact.
	m.protected_until[0] = m.clock + 20.0
	t.check(is_equal_approx(a.next_attack - m.clock, Tuning.f("open.creature_grace_s")), "ordinary grace retained")
	b._drive(a, DT)
	await Kit.steps(self, 4)
	t.check(a.pos().distance_to(start) > 0.00001 and a.memory.warn_until == 0.0, "mobile before its first warning")
	m.clock = a.next_attack
	b._drive(a, DT)
	var s := a.memory
	if t.check(s.target_slot in [1,2,3] and b._visible(a.pos(),s.aim) \
			and is_equal_approx(s.warn_until - m.clock, a.cfg.windup + Beasts.FLIGHT_S), "reachable living target and full tell"):
		var pool: ManaPool = m.casters[s.target_slot].pool
		var mana := pool.mana
		m.clock = s.warn_until
		b._drive(a, DT)
		t.check(s.impact_time == m.clock and s.impact_at == s.aim and pool.mana < mana, "the vortex still reaches the locked spot from altitude")
	await Kit.close(self, m)
