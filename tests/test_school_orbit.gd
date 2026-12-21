extends "res://tests/duel_a_kit.gd"
const Orbit := preload("res://scripts/duel/school_orbit.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true,
	"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["triangle"]}


func _stroke(dots := 0) -> Stroke:
	return stroke("triangle", "orbit", 0.23, 0.0, 12, {"speed":1.2, "dots":dots})


func _lab() -> DuelMatch:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "school lab open")
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self, 45)
	return m


func _deploy(m: DuelMatch) -> Orbit:
	var orbit := m.court.get_node("SchoolOrbit") as Orbit
	await draw(m.court, _stroke())
	await Kit.steps(self, 70)
	t.check(orbit.left() == 3 and orbit.ring != null and orbit.ring.state == "circling", "three real shards deployed")
	return orbit


func test_practice_instant_orbit_follows_and_releases_regen() -> void:
	var lab := Lab.open(self, true, true) as Lab
	await Kit.steps(self, 50)
	var c := lab.court
	var orbit := c.get_node("SchoolOrbit") as Orbit
	var cs := c.casting
	var r := cs.recognizer.recognize(_stroke(), cs.read_opts())
	t.check(not cs.form_allowed("orbit", r), "first lesson protected")
	lab.toggle_lesson()
	t.check(cs.form_allowed("orbit", r) and not cs.will_charge(r), "practice unlocks the instant shape")
	await draw(c, _stroke())
	await Kit.steps(self, 65)
	if t.check(orbit.left() == 3 and cs.charge == null, "gesture releases without the aim click"):
		var ev := cs.last_event
		t.check(ev != null and ev.mana_after < ev.mana_before and ev.spec.form == "orbit", "paid once")
		var pt := orbit.ring.centre()
		c.wizards[0].f.teleport(pt + Vector3.RIGHT)
		t.check(orbit.ring.centre().distance_to(pt + Vector3.RIGHT) < 0.05, "ring follows the real torso")
		var pool := cs.pool
		pool.last_cast_time = -100.0
		pool.mana = 0.0
		pool.step(0.2)
		t.check(is_equal_approx(pool.mana, 0.2 * Tuning.f("mana.regen_per_s") * Tuning.f("orbit.regen_mult")), "only 75 percent regen")
		var start := pool.mana
		pool.ward_up = true
		pool.step(0.2)
		t.eq(pool.mana, start, "Ward still suspends refill entirely")
		pool.ward_up = false
		orbit.remaining = 0.005
		await Kit.steps(self, 3)
		t.check(orbit.left() == 0 and orbit not in c.solid.blade_walls and pool.orbit_regen == 1.0, "expiry restores the pool and removes collision")
	lab.queue_free()
	await Kit.steps(self, 3)


# Isolated incoming pieces of known momentum. Traverse SolidPieces' actual
# sweep, including its first-world-hit clipping, no direct intercept calls.
func _fixture(m: DuelMatch, orbit: Orbit, school: String, impulse: float, id: int) -> SolidPieces.Piece:
	var distance := float(orbit.data.ring_radius_m) + 0.55
	var pt := orbit.centre() + Vector3.FORWARD * distance
	return SpellPhysics.bolt({"cast":id, "school":school, "from":pt, "to":orbit.centre(),
		"size":0, "J":impulse, "speed":12.0, "caster":m.wizard(1).f})


func test_one_shard_per_crossing_fire_counter_and_power_budget() -> void:
	var m := await _lab()
	var orbit := await _deploy(m)
	if orbit.left() == 3:
		var cap := orbit.body_J
		t.check(cap > 0.0, "a positive finite share")
		var soft := _fixture(m, orbit, "water", cap * 0.5, 82001)
		await Kit.steps(self, 5)
		t.check(soft.state == SolidPieces.GONE and soft.outcome == "intercept" and orbit.left() == 2, "small crossing shot stops")
		var hard := _fixture(m, orbit, "earth", cap * 2.5, 82002)
		await Kit.steps(self, 5)
		t.check(hard.in_flight() and is_equal_approx(hard.mass_kg * hard.vel.length(), cap * 1.5), "large shot keeps its remainder")
		t.check(orbit.left() == 1 and orbit.intercepts == 2, "one charge spent across multiple ticks")
		hard.state = SolidPieces.GONE
		var fire := _fixture(m, orbit, "fire", cap * 0.5, 82003)
		await Kit.steps(self, 5)
		t.check(fire.in_flight() and is_equal_approx(fire.mass_kg * fire.vel.length(), cap * 0.5), "Fire keeps its full impulse")
		t.check(orbit.left() == 0 and orbit.melted == 1 and m.court.casting.pool.orbit_regen == 1.0, "empty ring no longer taxes the caster")
	await Kit.close(self, m)


func test_hostile_approach_gets_one_real_shard_at_a_time() -> void:
	var m := await _lab()
	var orbit := await _deploy(m)
	if orbit.left() == 3:
		var victim := m.wizard(1).f
		var target := orbit.centre() + Vector3.FORWARD * (float(orbit.data.ring_radius_m) + 0.42)
		victim.teleport(target, true)
		await Kit.steps(self, 29)
		t.eq([orbit.left(), orbit.strikes], [2, 1], "close foe draws one stab within the first half second")
		var p := orbit.last_shard
		if t.check(p != null and p.school == "ice" and p.kind == "stab" and p.caster == m.wizard(0).f, "real ice projectile"):
			t.check(is_equal_approx(p.p0, orbit.body_J) and not p.can_sever, "only one share at launch")
			var struck := false
			for blow: Dictionary in m.court.solid.blows:
				if blow.cast == p.cast and blow.fighter == victim and blow.J > 0.0:
					struck = true
			t.check(struck, "swept shard reached the real body")
		m._final_test()
		await Kit.steps(self, 3)
		var r := m.court.casting.recognizer.recognize(_stroke(), {"symbols":["triangle"]})
		t.check(orbit.left() == 0 and not orbit.allowed(r), "final test seals existing and future rings")
	await Kit.close(self, m)


func test_copies_replacement_high_shots_and_room_limits() -> void:
	var m := await _lab()
	var orbit := await _deploy(m)
	var cs := m.court.casting
	if orbit.left() == 3:
		var old := orbit.fx
		await draw(m.court, _stroke(2))
		await Kit.steps(self, 80)
		if t.check(orbit.left() == 5 and orbit.fx != old and m.court.solid.blade_walls.count(orbit) == 1, "two dots replace the ring with five shards"):
			var s := cs.last_event.spec
			var all_J := Tuning.f("orbit.total_power") * s.mass_kg * float(Tuning.arr("spell.bolt_speed_mps")[1])
			t.check(is_equal_approx(orbit.body_J * 5, all_J), "five do not multiply the total budget")
			var probe := SolidPieces.Piece.new()
			probe.form = "bolt"
			probe.caster = m.wizard(1).f
			probe.pos = orbit.centre() + Vector3.FORWARD * 3.0 + Vector3.UP
			var across := Vector3.BACK * 6.0
			t.check(orbit.cross_piece(probe, across).is_empty(), "high arcs pass")
			probe.pos -= Vector3.UP
			t.check(not orbit.cross_piece(probe, across).is_empty(), "a fast through-shot crosses in one step")
			probe.caster = m.wizard(0).f
			t.check(orbit.cross_piece(probe, across).is_empty(), "own projectiles pass")
	var read := cs.recognizer.recognize(_stroke(), {"symbols":["triangle"]})
	t.check(orbit.allowed(read), "the drawing is admitted in the offline lab")
	read.echo = true
	t.check(not orbit.allowed(read), "no Echo")
	read.echo = false
	m.opts.ranked = true
	t.check(Orbit.attach(m.court) == null and not orbit.allowed(read), "ranked stays sealed")
	m.opts.ranked = false
	m.opts.school_lab = false
	t.check(Orbit.attach(m.court) == null and not orbit.allowed(read), "ordinary duel stays sealed")
	await Kit.close(self, m)


func test_shards_do_not_each_consume_a_whole_bolt_of_ward() -> void:
	var m := await _lab()
	var orbit := m.court.get_node("SchoolOrbit") as Orbit
	await draw(m.court, _stroke(2))
	await Kit.steps(self, 80)
	var victim := m.wizard(1)
	var pane := DuelWard.of(victim)
	var ci: CasterInput = m.inputs[1]
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 5)
	if t.check(pane.up and orbit.left() == 5, "ready with a Ward and five shards"):
		var target := orbit.centre() - pane.facing() * (float(orbit.data.ring_radius_m) + 0.42)
		victim.f.teleport(target)
		await Kit.steps(self, 30)
		var outcome := orbit.last_shard.outcome if orbit.last_shard != null else "not launched"
		if t.check(orbit.left() == 4 and pane.strikes.size() == 1, "one real stab met the Ward (left %d, Ward %s, strikes %d, %s, facing %s, distance %.2f)" % [orbit.left(),pane.up,pane.strikes.size(),outcome,pane.facing(),orbit.centre().distance_to(victim.f.torso.global_position)]):
			var p := orbit.last_shard
			var share := Tuning.f("orbit.total_power") / 5.0
			var cost := SpellContact.ward_cost(orbit.body_J / share, p.charge_k) * share
			t.check(p.ward_hit and absf(float(pane.strikes[0].cost) - cost) < 0.01, "only the shard's share of the reference Ward cost")
			t.check(m.court.solid.blows.is_empty(), "no blade struck through the pane")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_sustained_enemy_beam_eats_shards_and_still_reaches_the_ward() -> void:
	var m := await _lab()
	var orbit := await _deploy(m)
	var pane := DuelWard.of(m.wizard(0))
	var ci: CasterInput = m.inputs[0]
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 5)
	var st := stroke("M", "beam", 0.23, 0.0, 12, {"speed":1.2})
	var cs: Caster = m.casters[1]
	var read := cs.recognizer.recognize(st, {"symbols":["M"]})
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	var e := CastEvent.new()
	e.spec = Grammar.compose(read, ctx)
	e.caster = m.wizard(1)
	e.result = read
	e.stroke = st
	e.slot = 1
	e.tip = e.caster.tip()
	e.lock_point = orbit.centre()
	e.aim_dir = e.tip.direction_to(e.lock_point)
	if t.check(pane.up and e.spec.form == "beam" and e.spec.subject == "fire", "an enemy draws a Fire Beam"):
		var beam := (m.court.get_node("DuelSpells") as DuelSpells).execute(e) as BeamFx
		await Kit.steps(self, 16)
		t.eq(orbit.left(), 3, "less than 0.2 seconds cannot spend a shard")
		await Kit.steps(self, 77)
		t.check(orbit.melted >= 1 and orbit.intercepts == 0, "sustained contact melts the ring without intercepting")
		t.check(is_instance_valid(beam) and pane.strikes.size() > 0, "the real beam reached the inner Ward")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
