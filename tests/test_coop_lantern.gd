extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Fast := preload("res://tests/coop_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Lantern := preload("res://scripts/duel/coop_lantern.gd")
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


## The first three exercises isolate one boss on a clear lane. The last
## exercise reaches the actual tenth gate with two real seat records.
func _stage(m: DuelMatch) -> Creature:
	m.coop_rules.due = m.clock + 18.0
	m.coop_rules.wave = 10
	var i: int = m.coop_rules._plan.find(Lantern.ID)
	for slot in m.score.size():
		m.wizard(slot).f.teleport(Vector3(6.0 - 1.25 * slot, 0.0, 7.0), true)
		m.cams[slot].yaw = PI
	await Kit.steps(self, 14)
	return m.coop_rules.beasts._spawn(i + 1, Lantern.ID, Vector3(6.0, 3.23, 0.0), 0.0, false)


func _lock(m: DuelMatch, a: Creature) -> void:
	var flight: float = m.coop_rules.beasts._lock_attack(a, m.wizard(0).f.torso.global_position)
	a.memory.started = m.clock
	a.memory.target_slot = 0
	a.memory.launched = false
	a.memory.warn_until = m.clock + float(a.cfg.windup) + flight


func _bolt(symbol: String) -> Stroke:
	return stroke(symbol, "bolt", 0.25, 0.0, 12, {"speed":1.2})


func _lamp(a: Creature) -> Vector3:
	return a.torso.to_global(Lantern.FACE)


func test_allies_open_the_shutter_early_and_a_third_paid_bolt_douses_it() -> void:
	var m := await _room(3, 3)
	var a := await _stage(m)
	var s := a.memory
	var observed := []
	m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary):
		if is_instance_valid(p.caster) and p.form == "bolt" and hit.get("first", false) \
				and hit.get("fighter") == a and hit.get("part") == a.torso:
			observed.append(p.caster.slot))
	for slot in 3:
		var cs: Caster = m.casters[slot]
		var at := _lamp(a)
		cs._on_released(_bolt("wave" if slot == 2 else "square"), at)
		var ev := cs.last_event
		if not t.check(cs.charge != null and ev != null and ev.mana_after < ev.mana_before,
				"seat %d actually paid for a Bolt" % slot):
			continue
		t.check(cs.fire({"point":at}) and is_equal_approx(cs.pool.mana, ev.mana_after),
			"release never refunds the allies' mana")
		t.eq(s.lantern, slot, "no automatic hit on release")
		await Kit.steps(self, 90)
		t.eq(s.lantern, slot + 1, "the real sweep advances the common pane by one")
	t.check(observed.has(0) and observed.has(1) and observed.has(2) and s.stress > 0.0,
		"three distinct allies hit the lantern with ordinary physical wear")
	t.check(s.has("lamp_shots") and s.lamp_shots.is_empty(), "the first actual contact spends each receipt")
	_lock(m, a)
	t.check(s.lantern == Lantern.DOUSED and s.warn_until > m.clock, "the vortex still locks and warns")
	await Kit.close(self, m)


func test_a_solo_wave_inside_the_flare_spares_mana_once_but_still_hits() -> void:
	var m := await _room(1, 1)
	var a := await _stage(m)
	var d: Beasts = m.coop_rules.beasts
	var s := a.memory
	var cs: Caster = m.casters[0]
	await draw(m.court, _bolt("wave"))
	var ev := cs.last_event
	_lock(m, a)
	var end := float(s.warn_until)
	var aim: Vector3 = s.aim
	if t.check(cs.charge != null and ev != null and ev.spec.subject == "water" and ev.mana_before > ev.mana_after,
			"the real short Water gesture can be held ready"):
		# The bearer orbits across the right pane while we draw.
		var left := a.torso.to_global(Lantern.FACE + Vector3(-0.43, 0.19, 0.12))
		t.check(cs.fire({"point":left}) and s.lantern == Lantern.CLOSED, "aim at the left pane while the shutter opens")
		await Kit.steps(self, 90)
		t.check(s.lantern == Lantern.DOUSED and s.warn_until == end and s.aim == aim,
			"a real solo Water contact during the flare leaves the footprint and deadline intact")
	var hits := []
	m.court.hits.landed.connect(func(hit: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary):
		if hit.spell_name == Lantern.ID and f == m.wizard(0).f:
			hits.append(hit.velocity.length()))
	m.clock = end
	var before := cs.pool.mana
	d._impact(a)
	m.court.hits.drain()
	t.check(is_equal_approx(cs.pool.mana, before) and s.lantern == Lantern.CLOSED,
		"only the doused volley skips its mana drain and the pane resets")
	# Resolve the identical footprint again in this physics step. Re-locking
	# on the wizard after their cast would also change the radial falloff.
	d._impact(a)
	m.court.hits.drain()
	t.check(cs.pool.mana < before, "the next vortex takes mana normally")
	if t.eq(hits.size(), 2, "both unguarded shots still hit"):
		t.check(is_equal_approx(float(hits[0]), float(hits[1]) * Lantern.POWER), "one bounded impulse reduction %s" % str(hits))
	await Kit.close(self, m)


func test_crack_open_steam_and_the_launch_deadline_are_different_states() -> void:
	var m := await _room(4, 2)
	var a := await _stage(m)
	var d: Beasts = m.coop_rules.beasts
	var s := a.memory
	var wicks := []
	Lantern.draw(wicks, a, m.clock, Beasts.FLIGHT_S)
	if t.eq(wicks.size(), 10, "two quiet five-voxel wicks mark the initial shutter"):
		var tip := a.torso.to_local(wicks[7][0])
		t.check(tip.is_equal_approx(Lantern.FACE + Vector3.BACK * 0.19),
			"the visible wick follows the same pane as the paid shot, above the brass")
	var seen := []
	for school: String in ["water", "earth", "water"]:
		t.check(Lantern.touch(s, school, m.clock, Beasts.FLIGHT_S), "thermal crack, open, quench")
		var cubes := []
		Lantern.draw(cubes, a, m.clock, Beasts.FLIGHT_S)
		t.check(cubes.size() > 0 and cubes.size() <= 90 and not seen.has(cubes.size()), "distinct bounded geometry")
		seen.append(cubes.size())
	t.check(not Lantern.touch(s, "water", m.clock, Beasts.FLIGHT_S), "no stacking")
	s.hp_ratio = 0.4
	_lock(m, a)
	t.eq(s.phase, 2, "second half still erupts outward")
	var stop := StaticBody3D.new()
	stop.collision_layer = VoxelPart.LAYER_WORLD
	var node := CollisionShape3D.new()
	var wall := BoxShape3D.new()
	wall.size = Vector3(6.0, 6.0, 0.25)
	node.shape = wall
	stop.add_child(node)
	m.court.add_child(stop)
	stop.global_position = Vector3(6.0, 2.0, 3.5)
	await Kit.steps(self, 3)
	d._impact(a)
	t.check(m.court.hits.size() == 0 and s.lantern == Lantern.CLOSED,
		"new cover still intercepts the shot and spends the quench")
	var cs: Caster = m.casters[0]
	cs._on_released(_bolt("square"), _lamp(a))
	t.check(cs.fire({"point":_lamp(a)}), "a real Earth Bolt at the shutter")
	await Kit.steps(self, 90)
	t.check(s.lantern == Lantern.CLOSED and s.has("lamp_shots") and s.lamp_shots.is_empty(),
		"the wall spends the paid contact, no crack behind it")
	t.check(not Lantern.touch(s, "water", m.clock, Beasts.FLIGHT_S), "no thermal shock in phase two")
	_lock(m, a)
	var edge := float(s.warn_until) - Beasts.FLIGHT_S
	t.check(Lantern.opening(s, edge - DT, Beasts.FLIGHT_S) > 0.0 and Lantern.opening(s, edge, Beasts.FLIGHT_S) == 0.0,
		"launch, not the later ground impact, is the deadline")
	t.check(not Lantern.touch(s, "water", edge, Beasts.FLIGHT_S) and not Lantern.touch(s, "earth", edge + DT, Beasts.FLIGHT_S),
		"no rewriting a committed vortex in flight")
	await Kit.close(self, m)


func test_tenth_gate_recovers_the_same_lamp_and_forgets_it_after_the_shot() -> void:
	var m := await _room(2, 2)
	var a: Creature
	for i in 1000:
		Fast.accelerate(m)
		if m.coop_rules.wave == 10 and not m.coop_rules.beasts.active.is_empty():
			a = m.coop_rules.beasts.active[0]
			break
		Fast.defeat(m)
		await Kit.steps(self, 1)
	if not t.check(a != null and a.cid == Lantern.ID, "actual tenth gate"):
		await Kit.close(self, m)
		return
	_lock(m, a)
	var pose := Pose.new()
	var opening := pose.capture(m, 0)
	t.check(not opening.beasts[0].has("lantern"), "an intact shutter adds no traffic")
	Lantern.touch(a.memory, "water", m.clock + 0.1, Beasts.FLIGHT_S)
	var wet := pose.capture(m, 0)
	t.check(pose.valid_beasts(m, wet) and wet.beasts[0].get("lantern") == Lantern.DOUSED
		and not wet.beasts[0].has("lamp_shots"), "only the visible result goes on the wire")
	m.coop_rules.beasts._impact(a)
	var clear := pose.capture(m, 0)
	await Kit.close(self, m)
	var peer := await _room(2, 2, true)
	pose.freeze(peer)
	for bad in [-1, 0, 4, 1.0, "3"]:
		var broken := wet.duplicate(true)
		broken.beasts[0].lantern = bad
		t.check(not pose.apply(peer, broken) and peer.coop_rules.cleared == 0, "malformed lantern rejected before mutation")
	if t.check(pose.apply(peer, opening), "recover the shutter from clock and phase"):
		var copy: Creature = peer.coop_rules.beasts.active[0]
		var view: Variant = preload("res://scripts/duel/coop_view.gd").attach(peer)
		view._process(0.0)
		t.check(view._countdown > 0 and not view._hint.is_empty() and view._tome_hint.is_empty(),
			"guest sees the timed Water window, not a Library hint")
		t.check(pose.apply(peer, wet) and copy.memory.lantern == Lantern.DOUSED, "the shared result survives a lost gate")
		view._process(0.0)
		t.check(view._countdown == 0 and view._hint == Lantern.note(copy.memory, peer.clock, Beasts.FLIGHT_S),
			"guest sees a dimmed, still dangerous vortex")
		t.check(pose.apply(peer, clear) and copy.memory.lantern == Lantern.CLOSED,
			"missing field on the next full state clears stale steam")
	await Kit.close(self, peer)
