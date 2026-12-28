extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const ROOM := {"arena": "lake", "mode": "net", "party": true, "open_arena": true,
	"players": 8, "dedicated": true, "probe": true, "seed": 7}


func _fight(m: DuelMatch) -> void:
	for ci: CasterInput in m.inputs:
		ci.press(ci.wand_hand())
		ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 120), "everyone bows")
	await Kit.steps(self, 24)


func test_body_camera_shield_and_clock_survive_returns() -> void:
	var m := Kit.start(self, ROOM)
	await _fight(m)
	t.check(m.score.size() == 8 and m.round_s() == 480.0 and m.opts.open_arena, "eight for eight minutes")
	for s in 8:
		for other in 8:
			t.eq(bool(m.cams[s].cull_mask & MagisterCam.caster_layer(other)), s == other, "private pen")
	var old := m.wizard(7)
	var seat := OrdanHud.attach(m.court, m.casters[7].pool)
	seat.bind_duel(m, 7)
	old.f.blood = 58.0
	t.eq(OrdanHud.health_percent(seat.health_fraction()), 58, "seat seven owns this heart")
	var trap := RuneTrap.carve(m.court, "ice", Vector3.ZERO, 1, 1.0, old.f)
	var cam: MagisterCam = m.cams[7]
	var pen: CasterInput = m.inputs[7]
	var cs: Caster = m.casters[7]
	cs.pool.mana = 3.0
	m.credit(7, 1)
	m.credit(7, 0)
	Kit.both_hands_off(old.f)
	await Kit.steps(self, 5)
	t.check(m.is_out(7) and not pen.can_cast and m.score[0] == 2 and m.score[1] == 0, "both hands pay last hitter")
	var deadline: float = m.return_at[7]
	t.check(deadline > m.clock + 4.9 and deadline < m.clock + 5.01, "five seconds")
	m.clock = deadline - 0.05
	await Kit.steps(self, 3)
	t.check(m.is_out(7) and not pen.holds.is_empty(), "still waiting")
	await Kit.steps(self, 7)
	var w := m.wizard(7)
	t.check(m.life[7] == 1 and not m.is_out(7) and not is_instance_valid(old), "new body")
	t.eq(seat.health_fraction(), 1.0, "the same HUD reads the returning body")
	t.check(is_instance_valid(trap) and trap.caster == w.f, "waiting rune belongs to the returning wizard")
	t.check(pen.wizard == w and cs.wizard == w and cam.wizard == w and pen.can_begin(pen.wand_hand()), "same controller")
	t.check(w.f.alive and m.court.rules.voxels_lost(w) == 0 and cs.pool.mana == Tuning.f("mana.max"), "full health and mana")
	t.eq(m.court.wizards.size(), 8, "one wizard per seat")
	for i in 7:
		t.check(w.f.torso.global_position.distance_to(m.wizard(i).f.torso.global_position) >= 14.9, "15 metre gate")
	t.check(w.f.untouchable and m.protected_until[7] > m.clock + 1.9, "shield on arrival")
	t.check(Kit.cut(w.f).is_empty() and m.court.rules.voxels_lost(w) == 0, "no protected wound")
	pen.press(pen.wand_hand())
	t.check(pen.drawing and not w.f.untouchable and m.protected_until[7] == 0.0, "drawing spends protection")
	pen.cancel("button")
	# Keep uncommitted ink alive beyond the return delay.
	var trace := WandTrace.start(w, w.tip() + Vector3.FORWARD * 8, Stroke.new())
	m.credit(7, 7)
	w.f.die("bleed")
	await Kit.steps(self, 2)
	t.eq(m.score, [2,0,0,0,0,0,0,0], "no self or previous life credit")
	m.clock = m.return_at[7] - 0.01
	await Kit.steps(self, 5)
	m.clock = m.protected_until[7] - 0.01
	await Kit.steps(self, 6)
	t.check(not is_instance_valid(trace), "the courtyard drops the old caster's in-progress ink")
	t.check(m.life[7] == 2 and not m.wizard(7).f.untouchable and m.round_i == 1, "expiry and second return")
	t.check(not Kit.cut(m.wizard(7).f).is_empty(), "the new body takes damage after expiry")
	await Kit.close(self, m)


func test_everyone_can_be_out_together_and_leavers_do_not_return() -> void:
	var opts := ROOM.duplicate()
	opts.arena = "library"
	opts.players = 5
	var m := Kit.start(self, opts)
	await _fight(m)
	m.credit(0, 2)
	m.clock += 5.01
	for i in 5:
		m.court.rules._out(m.wizard(i), "ring_out")
	m.leave_open(3)
	await Kit.steps(self, 5)
	t.check(m.phase == "fight" and not m.decided and m.score[2] == 0, "even all out, old contact expired")
	m.clock += 5.0
	await Kit.steps(self, 5)
	t.eq(m.life, [1,1,1,0,1], "no disconnected ghosts")
	for i in [0,1,2,4]:
		t.check(not m.is_out(i) and m.wizard(i).f.alive, "alive again")
		for j in [0,1,2,4]:
			if i != j:
				t.check(m.wizard(i).f.torso.global_position.distance_to(m.wizard(j).f.torso.global_position) > 1.4, "distinct returns")
	m.clock = m.round_s() - 0.02
	await Kit.steps(self, 6)
	t.check(m.decided and m.winner == -1 and m.last.cause == "draw", "tie on time")
	await Kit.close(self, m)


func test_hit_credit_and_target_win_without_an_extra_round_point() -> void:
	var opts := ROOM.duplicate()
	opts.players = 4
	var m := Kit.start(self, opts)
	await _fight(m)
	var f := m.wizard(1).f
	var h := HitEvent.new()
	h.kind = "blunt"
	h.caster_id = 3
	h.school = "earth"
	h.velocity = Vector3.FORWARD * 14.0
	h.point = f.torso.global_position
	h.mass_kg = 1.0
	m.court.hits.push(h, f, f.torso)
	m.court.hits.drain()
	m.court.rules._out(m.wizard(1), "ring_out")
	t.eq(m.score[3], 1, "last actual contact before falling")
	m.score[3] = 14
	m.credit(2, 3)
	m.wizard(2).f.die("heart")
	await Kit.steps(self, 3)
	t.check(m.decided and m.winner == 3 and m.score[3] == 15 and m.last.cause == "score", "one match, no extra point")
	await Kit.close(self, m)


func test_offline_seven_bots_and_local_control_after_death() -> void:
	var m := Kit.start(self, {"mode": "bot", "foe": "bot", "open_arena": true, "training": true, "players": 8, "arena": "lake"})
	t.eq(m.training_bots.size(), 7, "seven opponents")
	var ci: CasterInput = m.inputs[0]
	ci.press(ci.wand_hand())
	ci.unpress(ci.wand_hand())
	t.check(await Kit.wait_phase(self, m, "fight", 240), "all eight bowed")
	await Kit.steps(self, 75)
	m.wizard(0).f.die("heart")
	m.wizard(6).f.die("heart")
	await Kit.steps(self, 6)
	m.clock = m.return_at[0] - 0.03
	await Kit.steps(self, 14)
	t.check(m.life[0] == 1 and m.life[6] == 1 and m.cams[0].current and ci.wizard == m.wizard(0), "player returns")
	t.check(m.training_bots[5].wizard == m.wizard(6) and m.training_bots.size() == 7, "new bot has that seat")
	var before: int = m.casters[6].events.size()
	for step in 6 * Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		if m.casters[6].events.size() > before:
			break
	t.check(m.casters[6].events.size() > before, "respawned bot draws and attacks again")
	await Kit.close(self, m)


## The old wizard and all its children are still valid for the rest of
## this step. The next wizard's flight scans the shared debris list now.
func test_return_during_another_wizards_flight_skips_retired_chunks() -> void:
	var opts := ROOM.duplicate()
	opts.merge({"arena":"alchemy_lab", "players":6, "seed":804023}, true)
	var m := Kit.start(self, opts)
	await _fight(m)
	var k := m.court.knock
	var old := m.wizard(5)
	var old_id := old.f.get_instance_id()
	var live := m.wizard(0).f
	live.teleport(Vector3.ZERO, true)
	var velocity := Vector3(12, 9, 0)
	# Register physical pieces explicitly so the headless test needs no mesh.
	var retired := Chunk.new()
	var dropping := Chunk.new()
	var nearby := Chunk.new()
	for piece: Chunk in [retired, dropping, nearby]:
		piece.collision_layer = 0
		piece.collision_mask = 0
		var holder: Node = old if piece == retired else m.court
		holder.add_child(piece)
		piece.global_position = live.torso.global_position
		piece.linear_velocity = velocity
		Chunk.all.append(piece)
	dropping.queue_free()
	var flight := {"f":live, "t":1.0, "age":0.0, "peak":0.0, "v":Vector3.ZERO, "dv":2.0, "tamed":{}, "struck":{}}
	k.flights[live.get_instance_id()] = flight
	k.flights[old_id] = flight.merged({"f":old.f, "tamed":{}}, true)
	k.downs[old_id] = old.f
	m.court.rules._out(old, "ring_out")
	m.respawn(5, m.court.spawns[5].position, 0.0)
	t.check(is_instance_valid(retired) and not retired.is_inside_tree() and Chunk.all.has(retired), "retired piece awaiting deletion")
	k._flights(1.0 / 120.0)
	k._guards()
	t.check(not k.flights.has(old_id) and not k.downs.has(old_id), "flight and recovery stop with the old body")
	t.check(not flight.tamed.has(retired.get_instance_id()) and not flight.tamed.has(dropping.get_instance_id()), "no stale piece was counted")
	t.check(dropping.linear_velocity == velocity, "pending deletion leaves velocity untouched")
	var caps := Tuning.arr("knockback.loose_cap")
	t.check(flight.tamed.has(nearby.get_instance_id()) and is_equal_approx(nearby.linear_velocity.x, 2.0 * float(caps[0]))
		and is_equal_approx(nearby.linear_velocity.y, float(caps[1])), "live piece still takes both caps")
	nearby.linear_velocity = velocity
	k._flights(1.0 / 120.0)
	t.eq(nearby.linear_velocity, velocity, "cap still applied only once per flight")
	await Kit.close(self, m)
