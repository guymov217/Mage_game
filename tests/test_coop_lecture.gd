extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Lecture := preload("res://scripts/duel/coop_lecture.gd")
const Beasts := preload("res://scripts/duel/coop_creatures.gd")
const DT := 1.0 / 120.0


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


## The first two exercises isolate one boss on a clear lane. The last
## exercise reaches the actual fifth gate with two real seat records.
func _stage(m: DuelMatch) -> Creature:
	m.coop_rules.due = m.clock + 18.0
	m.coop_rules.wave = 5
	var i: int = m.coop_rules._plan.find(Lecture.ID)
	for slot in m.score.size():
		m.wizard(slot).f.teleport(Vector3(6.0 - 1.25 * slot, 0.0, 7.0), true)
		m.cams[slot].yaw = PI
	await Kit.steps(self, 14)
	return m.coop_rules.beasts._spawn(i + 1, Lecture.ID, Vector3(6.0, 1.7, 0.0), 0.0, false)


func _lock(m: DuelMatch, a: Creature) -> void:
	var flight: float = m.coop_rules.beasts._lock_attack(a, m.wizard(0).f.torso.global_position)
	a.memory.started = m.clock
	a.memory.target_slot = 0
	a.memory.launched = false
	a.memory.warn_until = m.clock + float(a.cfg.windup) + flight


func _bolt(symbol: String) -> Stroke:
	return stroke(symbol, "bolt", 0.25, 0.0, 12, {"speed":1.2})


func test_a_paid_solo_release_can_steal_the_opening_but_only_a_live_hit_gets_bonus_wear() -> void:
	var m := await _room(1, 1)
	var a := await _stage(m)
	var d: Beasts = m.coop_rules.beasts
	a.next_attack = m.clock
	d._drive(a, DT)
	var s := a.memory
	t.check(s.target_slot == 0 and Lecture.remaining(s, m.clock) == 1.0
		and is_equal_approx(s.warn_until - m.clock, 5.0 + Beasts.FLIGHT_S), "ordinary attack writes for five seconds")
	var cs: Caster = m.casters[0]
	await draw(m.court, _bolt("M"))
	var ev := cs.last_event
	if t.check(cs.charge != null and ev != null and ev.spec.subject == "fire"
			and ev.mana_after < ev.mana_before, "a real clean Fire Bolt waits at the tip"):
		t.check(s.warn_until > m.clock and is_equal_approx(cs.pool.mana, ev.mana_after),
			"no answer before release, even when the gesture is complete")
		var observed := []
		m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
			if p.caster == m.wizard(0).f and hit.get("first", false) and hit.get("fighter") == a:
				observed.append([s.stress, hit.J]))
		t.check(cs.fire({"point":a.part_target("mantle")}), "the charged Bolt really fires")
		t.check(is_zero_approx(s.warn_until) and s.target_slot == -1 and a.telegraph == 0.0
			and is_equal_approx(cs.pool.mana, ev.mana_before) and is_zero_approx(s.stress),
			"one paid release returns mana and stops the attack without an automatic hit")
		await Kit.steps(self, 95)
		if t.check(not observed.is_empty(), "the real swept Fire missile hit the chalk"):
			var expected := 0.5 * clampf(sqrt(float(observed[0][1]) / Creature.STANDARD_BLOW), 0.2, 1.7)
			t.check(is_equal_approx(observed[0][0], expected) and s.stress > expected
				and s.has("copies") and s.copies.is_empty(), "only its first direct hit adds half a share to ordinary wear")
	_lock(m, a)
	t.check(Lecture.remaining(s, m.clock) == 0.0 and a.cfg.windup < Lecture.WRITE_S,
		"no second refund opportunity in this half")
	await Kit.close(self, m)


func test_an_ally_can_copy_the_second_lesson_once_without_erasing_the_follow_up() -> void:
	var m := await _room(4, 3)
	var a := await _stage(m)
	var s := a.memory
	s.hp_ratio = 0.45
	_lock(m, a)
	t.check(s.phase == 2 and Lecture.subject(s) == "earth", "second half writes Earth")
	var due := float(s.warn_until)
	var ordinary := float(s.quick_windup)
	for i in [0, 1, 3, 2]:
		var slot := int(i)
		var cs: Caster = m.casters[slot]
		cs._on_released(_bolt("M" if slot == 0 else "square"), a.pos())
		var ev := cs.last_event
		if not t.check(cs.charge != null and ev != null and ev.mana_after < ev.mana_before,
				"seat %d charged a paid answer" % slot):
			continue
		var point := cs.wizard.tip() + Vector3.UP * 3.0 if slot == 1 else a.pos()
		t.check(cs.fire({"point":point}), "seat %d released" % slot)
		if slot in [0, 1]:
			t.check(s.warn_until == due and is_equal_approx(cs.pool.mana, ev.mana_after),
				"wrong element or direction leaves every ally's chance intact")
		elif slot == 3:
			t.check(s.warn_until == 0.0 and is_equal_approx(cs.pool.mana, ev.mana_before),
				"the fourth seat saves a teammate and is refunded")
		else:
			t.check(is_equal_approx(cs.pool.mana, ev.mana_after),
				"the other matching Bolt cast in the same tick still costs mana")
	t.check(s.has("copies") and s.copies.size() == 1 and s.get("repeat", false)
		and is_equal_approx(a.next_attack, m.clock + 0.25), "one receipt, one scheduled follow-up")
	_lock(m, a)
	t.check(is_equal_approx(float(a.cfg.windup), ordinary) and Lecture.remaining(s, m.clock) == 0.0,
		"the next fast blow has a full ordinary tell")
	await Kit.close(self, m)


func test_cover_and_the_launch_edge_close_the_copy_window_even_for_a_matching_bolt() -> void:
	var m := await _room(3, 2)
	var a := await _stage(m)
	var s := a.memory
	_lock(m, a)
	var stop := StaticBody3D.new()
	stop.collision_layer = VoxelPart.LAYER_WORLD
	var node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 4.0, 0.25)
	node.shape = box
	stop.add_child(node)
	m.court.add_child(stop)
	stop.global_position = Vector3(6.0, 1.7, 3.5)
	await Kit.steps(self, 3)
	var cs: Caster = m.casters[0]
	cs._on_released(_bolt("M"), a.pos())
	t.check(cs.fire({"point":a.pos()}) and s.warn_until > m.clock and not s.has("copies"),
		"an intervening wall keeps a correct answer out")
	stop.queue_free()
	await Kit.steps(self, 4)
	var edge := float(s.started) + Lecture.WRITE_S
	t.check(Lecture.remaining(s, edge - DT) > 0.0 and Lecture.remaining(s, edge) == 0.0,
		"the last chalk stroke, not the later floor impact, closes the window")
	m.clock = edge + DT
	m.coop_rules.beasts._drive(a, DT)
	var ally: Caster = m.casters[1]
	ally._on_released(_bolt("M"), a.pos())
	t.check(ally.fire({"point":a.pos()}) and s.launched and s.warn_until > m.clock and not s.has("copies"),
		"the committed attack cannot be undone during flight")
	await Kit.close(self, m)


func test_the_real_fifth_gate_recovers_the_same_glyph_and_clock_without_a_new_message() -> void:
	var m := await _room(2, 2)
	var a: Creature
	for i in 500:
		Fast.accelerate(m)
		if m.coop_rules.wave == 5 and not m.coop_rules.beasts.active.is_empty():
			a = m.coop_rules.beasts.active[0]
			break
		Fast.defeat(m)
		await Kit.steps(self, 1)
	if not t.check(a != null and a.cid == Lecture.ID, "actual fifth gate"):
		await Kit.close(self, m)
		return
	_lock(m, a)
	var pose := Pose.new()
	var snap := pose.capture(m, 0)
	t.check(pose.valid_beasts(m, snap) and not snap.beasts[0].has("question_phase")
		and not snap.beasts[0].has("copies"), "the wire retains only existing roster and warning fields")
	var moment := float(a.memory.started) + 2.5
	var cubes := []
	Lecture.write(cubes, a, a.pos() + Vector3.BACK * 12.0, moment)
	t.check(cubes.size() > 100 and cubes.size() <= 128, "bounded, depth-tested writing with a chalk holder")
	await Kit.close(self, m)
	var peer := await _room(2, 2, true)
	pose.freeze(peer)
	if t.check(pose.apply(peer, snap), "a late snapshot recovers the lecturer without the gate"):
		var copy: Creature = peer.coop_rules.beasts.active[0]
		t.check(Lecture.subject(copy.memory) == "fire" and is_equal_approx(Lecture.remaining(copy.memory, moment), 0.5),
			"same lesson and half the writing time left")
		var back := []
		Lecture.write(back, copy, copy.pos() + Vector3.FORWARD * 12.0, moment)
		t.check(back.size() == cubes.size() and (back[0][0] as Vector3).x > copy.pos().x
			and (cubes[0][0] as Vector3).x < copy.pos().x, "peers on opposite sides see the same left-to-right M")
	await Kit.close(self, peer)
