extends "res://tests/duel_a_kit.gd"
const Orbit := preload("res://scripts/duel/school_orbit.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true,
	"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["square", "spiral"]}


func _lab() -> DuelMatch:
	var m := Kit.start(self, LAB.duplicate(true))
	t.check(await Kit.fight(self, m), "school lab open")
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	await Kit.steps(self, 45)
	return m


func _cast(m: DuelMatch, school: String, dots := 0) -> Orbit:
	var o := m.court.get_node("SchoolOrbit") as Orbit
	var symbol := "square" if school == "earth" else "spiral"
	# The two pauses must both sit inside the spiral, clear of the
	# transition to its horizontal loop.
	var dotted_air := school == "air" and dots == 2
	var gesture := stroke(symbol, "orbit", 0.31 if dotted_air else 0.23, 0.0, 100 if dotted_air else 12,
		{"speed":1.2, "dots":dots})
	var cs := m.court.casting
	var r := cs.recognizer.recognize(gesture, cs.read_opts())
	t.check(o.allowed(r) and not cs.will_charge(r), "%s admitted on release" % school)
	await draw(m.court, gesture)
	await Kit.steps(self, 80)
	var ev := cs.last_event
	t.check(ev != null and ev.spec.subject == school and ev.spec.form == "orbit"
		and ev.mana_after < ev.mana_before and cs.charge == null, "%s paid on the actual gesture" % school)
	if t.check(o.ring != null and o.ring.state == "circling" and o.school == school
			and o.ring.school == school and o.left() == 3 + dots, "%s deployed %d/%d (copies %d)" % [school,
				o.left(), 3 + dots, ev.spec.copies if ev != null else 0]):
		var expected := 0.7 if school == "earth" else 1.0
		t.check(is_equal_approx(o.ring.turn_k, expected), "%s turn rate" % school)
		var total := Tuning.f("orbit.total_power") * ev.spec.mass_kg * float(Tuning.arr("spell.bolt_speed_mps")[1])
		t.check(is_equal_approx(o.body_J * o.left(), total), "%s shares one total" % school)
	return o


# Only the approaching missile is staged. The actual SolidPieces sweep
# chooses the contact and resolves any later hits against the new path.
func _shot(m: DuelMatch, o: Orbit, school: String, key: int, impulse: float, speed := 12.0) -> SolidPieces.Piece:
	var start := o.centre() + Vector3.FORWARD * (float(o.data.ring_radius_m) + 0.55)
	return SpellPhysics.bolt({"cast":key, "school":school, "from":start, "to":o.centre(),
		"size":0, "J":impulse, "speed":speed, "caster":m.wizard(1).f})


func test_earth_stops_a_small_shot_banks_a_strong_one_and_loses_to_air() -> void:
	var m := await _lab()
	var o := await _cast(m, "earth")
	if o.left() == 3:
		var cap := o.body_J
		var soft := _shot(m, o, "fire", 85001, cap * 0.5)
		await Kit.steps(self, 5)
		t.check(soft.state == SolidPieces.GONE and soft.outcome == "intercept" and o.left() == 2,
			"a stone stops Fire instead of melting")
		var hard := _shot(m, o, "water", 85002, cap * 2.5)
		var initial := hard.vel
		await Kit.steps(self, 5)
		var angle := rad_to_deg(initial.angle_to(hard.vel))
		t.check(hard.in_flight() and angle > 0.0 and angle <= 10.01 and absf(hard.vel.y) < 0.01
			and absf(hard.pos.x - o.centre().x) > 0.01, "the next sweep follows a bounded lateral turn")
		t.check(is_equal_approx(hard.mass_kg * hard.vel.length(), cap * 1.5) and o.left() == 1,
			"one stone spent, one share taken")
		hard.state = SolidPieces.GONE
		var wind := _shot(m, o, "air", 85003, cap * 0.5)
		await Kit.steps(self, 5)
		t.check(wind.in_flight() and is_equal_approx(wind.mass_kg * wind.vel.length(), cap * 0.5)
			and o.intercepts == 2 and o.left() == 0 and m.court.casting.pool.orbit_regen == 1.0,
			"Air scatters the final block, passes intact, restores the pool")
	await Kit.close(self, m)


func test_air_reaches_actual_steam_and_redirects_only_light_affordable_shots() -> void:
	var m := await _lab()
	var o := await _cast(m, "air")
	if o.left() == 3:
		var matter := m.court.matter
		matter.surface._cloud(matter, 85101, o.ring.bodies[0].at)
		matter.surface._cloud(matter, 85102, o.centre() + Vector3.FORWARD * 5.0)
		await Kit.steps(self, 12)
		var active := []
		for cloud: Dictionary in matter.clouds:
			if cloud.density > 0.0:
				active.append(cloud.id)
		t.check(85101 not in active and 85102 in active and o.left() == 3, "only nearby steam disperses")
		var cap := o.body_J
		var light := _shot(m, o, "fire", 85103, cap * 0.5, maxf(12.0, cap))
		var level := light.pos.y
		await Kit.steps(self, 12)
		t.check(light.in_flight() and light.pos.y > level + 0.7 and light.vel.y > 0.0 and light.contacts == 0
			and light.caster == m.wizard(1).f and is_equal_approx(light.mass_kg * light.vel.length(), cap * 0.5)
			and o.left() == 2, "light missile actually climbs intact past the caster")
		light.state = SolidPieces.GONE
		var strong := _shot(m, o, "water", 85104, cap * 1.5, maxf(12.0, cap * 2.0))
		var before := strong.vel
		await Kit.steps(self, 4)
		t.check(strong.in_flight() and strong.vel.is_equal_approx(before) and o.left() == 1
			and is_equal_approx(strong.mass_kg * strong.vel.length(), cap * 0.5),
			"a light but over-budget shot passes weakened with its original heading")
		strong.state = SolidPieces.GONE
		var heavy := _shot(m, o, "earth", 85105, cap * 0.5, cap * 0.5)
		t.check(is_equal_approx(heavy.mass_kg, 1.0), "exactly one kilogram")
		before = heavy.vel
		await Kit.steps(self, 12)
		t.check(heavy.in_flight() and heavy.vel.is_equal_approx(before) and heavy.mass_kg > 0.0
			and heavy.mass_kg < 1.0 and o.left() == 0 and o.intercepts == 3,
			"even a slow one-kilogram shot is weakened once, never blocked or lifted")
	await Kit.close(self, m)


func test_each_body_strikes_once_with_its_own_material_and_respects_ward() -> void:
	for school: String in ["earth", "air"]:
		for guarded: bool in [false, true]:
			var m := await _lab()
			var o := await _cast(m, school, 2 if guarded else 0)
			var victim := m.wizard(1)
			var pane := DuelWard.of(victim)
			var ci: CasterInput = m.inputs[1]
			if guarded:
				ci.press(1 - ci.wand_hand())
				await Kit.steps(self, 5)
				t.check(pane.up, "Ward raised")
			if o.ring != null:
				var axis := -pane.facing() if guarded else Vector3.FORWARD
				# Keep the ward bearer on the floor. Feet at chest height
				# put him airborne and lower his Ward on the next tick.
				victim.f.teleport(o.centre() + axis * (float(o.data.ring_radius_m) + 0.42))
				await Kit.steps(self, 29)
				var p := o.last_shard
				if t.check(p != null and o.strikes == 1 and o.left() == (4 if guarded else 2), "%s one strike (guard %s, %d left, %d fired)" % [school, guarded, o.left(), o.strikes]):
					t.check(p.school == school and not p.can_sever and is_equal_approx(p.p0, o.body_J),
						"%s real body with its own budget" % school)
					t.check((p.kind == "push" and p.cls == "gust" and p.energy) if school == "air"
						else (p.kind == "blunt" and p.mat == "stone_chunk" and not p.energy),
						"%s distinct impact" % school)
					if guarded:
						var share := Tuning.f("orbit.total_power") / 5.0
						var cost := SpellContact.ward_cost(o.body_J / share, p.charge_k) * share
						t.check(p.ward_hit and pane.strikes.size() == 1
							and absf(float(pane.strikes[0].cost) - cost) < 0.01 and m.court.solid.blows.is_empty(),
							"%s Ward crossed %s, outcome %s, cost %.2f, strikes %s, blows %d" % [school,
								p.ward_hit, p.outcome, cost, pane.strikes, m.court.solid.blows.size()])
					else:
						var struck := false
						for blow: Dictionary in m.court.solid.blows:
							if blow.cast == p.cast and blow.fighter == victim.f and blow.J > 0.0:
								struck = true
						t.check(struck, "%s actually delivered its physical impulse" % school)
			if guarded:
				ci.unpress(1 - ci.wand_hand())
			await Kit.close(self, m)
