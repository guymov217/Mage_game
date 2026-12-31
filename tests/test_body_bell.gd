extends "res://tests/duel_a_kit.gd"
## Ring the bell with a thrown wizard (docs/plans/fun_plan_he.md, build 3). The bell tolls for nobody, so the thrower flies
## too; whoever is still under the no-juggling guard is only nudged; every old answer to a bell still answers this one.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const View := preload("res://scripts/ordan/maps/relic_view.gd")


func _room(count := 2, guest := false, more := {}) -> DuelMatch:
	var o := {"mode": "net", "arena": "bell_market", "party": true, "players": count, "round_s": 40.0, "final_test_at_s": 39.0,
		"replica": guest, "dedicated": not guest, "local_slot": 1}
	o.merge(more, true)
	var m := Kit.start(self, o)
	m._fight()
	# (The pulses of the party are another push of their own: not in these throws.)
	var pulses := m.court.get_node_or_null("PartyRules")
	if pulses != null:
		pulses.set_physics_process(false)
	return m


func _stagger_mps() -> float:
	return float(Tuning.arr("knockback.tier_dv")[1]) * Tuning.f("knockback.tier_edge_k")


## Steps until the second toll, watching how fast `slots` are carried up by it.
func _toll(m: DuelMatch, p: Dictionary, slots: Array) -> Dictionary:
	while p.state == m.court.relics.ACTIVE:
		await Kit.steps(self, 1)
	var up := {}
	for s: int in slots:
		up[s] = -INF
	for tick in 10:
		for s: int in slots:
			up[s] = maxf(up[s], Knockback.com_velocity(m.wizard(s).f).y)
		await Kit.steps(self, 1)
	return up


func test_a_thrown_wizard_rings_the_bell_and_it_throws_his_thrower() -> void:
	var m := _room()
	var r: Variant = m.court.relics
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	var rang := await Bells.throw_at(self, m, p, 0, 1)
	if not t.check(rang >= 0, "his body rang the bell"):
		await Kit.close(self, m)
		return
	var row: Array = Bells.rows(m, "body_bell")
	t.check(row.size() == 1 and row[0].slot == 1 and row[0].thrower == 0 and float(row[0].speed) >= 2.4, "one row: who, by whom, how fast")
	t.check(p.by_body and p.owner == -1 and p.state == r.ACTIVE, "the bell is nobody's")
	t.check(absf(float(p.due) - m.clock - Tuning.f("relics.guard_s")) < 0.02, "the usual warning, %.2f s" % Tuning.f("relics.guard_s"))
	var reach := {}
	for s in 2:
		reach[s] = m.wizard(s).f.torso.global_position.distance_to(p.foot + Vector3.UP * 1.05)
	var up := await _toll(m, p, [0, 1])
	var hits := Bells.rows(m, "hazard").filter(func(e): return e.kind == "bell")
	print("   rang %d steps after the grip at %.2f m/s, metres from it at the strike %s, up m/s %s, victims %s" % [rang, row[0].speed, reach, up, hits.map(func(h): return h.victims)])
	t.check(hits.size() == 1 and 0 in hits[0].victims and 1 in hits[0].victims, "both of them in one toll")
	t.check(float(up[0]) > 2.0, "the smug thrower leaves the floor")
	t.check(float(up[1]) < _stagger_mps(), "the man who rang it stays under a stagger")
	t.check(p.state == r.SPENT and not p.by_body, "spent, and the mark went with it")
	m.court.knock.slammed.emit(m.wizard(1).f, {"wall": p.body, "at": p.foot, "normal": Vector3.RIGHT, "speed": 6.0}, 0)
	t.check(p.state == r.SPENT and Bells.rows(m, "body_bell").size() == 1, "a spent bell stays silent")
	await Kit.close(self, m)


func test_a_slow_brush_does_not_ring() -> void:
	for mps: float in [1.9, 5.6]:
		var m := _room()
		var p := Bells.bell(m)
		await Bells.stand(self, m, p, 0, 1, 1.35 if mps < 2.4 else 2.6)
		var f := m.wizard(1).f
		var way := -Bells.inward(p)
		Knockback._throw(m.court.knock, f, (way + Vector3.UP * 0.25).normalized() * mps, {"P": 0.0, "dv": mps, "tier": Knockback.DOWN,
			"dir": way, "at": f.torso.global_position, "blast": false, "tk": true, "school": "telekinesis", "thrower": 0})
		var near := INF
		for tick in 150:
			await Kit.steps(self, 1)
			for q: VoxelPart in f.parts:
				if is_instance_valid(q):
					near = minf(near, q.global_position.distance_to(Vector3(p.foot.x, q.global_position.y, p.foot.z)))
		print("   thrown at %.1f m/s: nearest limb %.2f m from its middle, rang %s" % [mps, near, not Bells.rows(m, "body_bell").is_empty()])
		t.check(near < 1.25, "he did reach the bell")
		t.eq(Bells.rows(m, "body_bell").size(), 1 if mps > 2.4 else 0, "only a hard slam rings (%.1f m/s)" % mps)
		await Kit.close(self, m)


func test_only_the_market_bell_rings_for_a_body() -> void:
	var m := _room()
	var r: Variant = m.court.relics
	for p: Dictionary in r.props:
		if p.kind == "bell":
			continue
		m.court.knock.slammed.emit(m.wizard(1).f, {"wall": p.body, "at": p.foot, "normal": Vector3.RIGHT, "speed": 6.0}, 0)
		t.check(p.state == r.READY, "a body leaves a %s alone" % p.kind)
	m.court.knock.slammed.emit(m.wizard(1).f, {"wall": m.court.low_walls[0], "at": Vector3.ZERO, "normal": Vector3.RIGHT, "speed": 6.0}, 0)
	Bells.gag("body_bell", false)
	m.court.knock.slammed.emit(m.wizard(1).f, {"wall": Bells.bell(m).body, "at": Vector3.ZERO, "normal": Vector3.RIGHT, "speed": 6.0}, 0)
	Bells.gag("body_bell", true)
	t.check(Bells.rows(m, "body_bell").is_empty() and Bells.bell(m).state == r.READY, "its switch silences it")
	await Kit.close(self, m)


func _water(m: DuelMatch, p: Dictionary) -> void:
	var ev := CastEvent.new()
	ev.tip = p.foot + Vector3.UP * 4.0
	ev.aim_dir = Vector3.DOWN
	ev.lock_point = p.foot + Vector3.UP
	ev.caster = m.wizard(0)
	ev.slot = 0
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	ctx.aim_dir = ev.aim_dir
	var rec := Recognizer.new()
	for salt in 60:
		var path := stroke(Grammar.school("water").symbol, "bolt", 0.25, 0.12, hash("waterbolt") % 100000 + salt, {"screen": Vector2(1600, 900)})
		var spec := Grammar.compose(rec.recognize(path, {"symbols": Caster.mvp_symbols()}), ctx)
		if spec != null and spec.subject == "water" and spec.form == "bolt" and not spec.backfire and spec.quality == RecognitionResult.Quality.CLEAN:
			ev.spec = spec
			break
	t.check(ev.spec != null and m.court.get_node("DuelSpells").execute(ev) != null, "a drawn water bolt")


func test_water_answers_a_body_rung_bell() -> void:
	var m := _room()
	var r: Variant = m.court.relics
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	await _water(m, p)
	for tick in 60:
		await Kit.steps(self, 1)
		if p.state == r.READY:
			break
	t.check(p.state == r.READY and not p.by_body and p.due == 0.0, "drowned before the second toll")
	await Kit.steps(self, 170)
	t.check(Bells.rows(m, "hazard").is_empty(), "nobody is thrown")
	# The same bell, rung by a spell afterwards, is today's bell: it spares its ringer, whatever happened to it before.
	m.wizard(0).f.teleport(p.foot + Bells.inward(p) * 2.0, true)
	m.wizard(1).f.teleport(p.foot + Bells.inward(p) * 2.6 + Bells.inward(p).cross(Vector3.UP) * 1.2, true)
	await Kit.steps(self, 5)
	t.check(r.contact(p.body, "air", 0) and not p.by_body and p.owner == 0, "primed by a spell")
	await _toll(m, p, [0])
	var hits := Bells.rows(m, "hazard")
	t.check(hits.size() == 1 and hits[0].victims == [1], "a bell rung by a spell spares its ringer")
	await Kit.close(self, m)


func test_a_ward_answers_it() -> void:
	var m := _room()
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	var w := m.wizard(0)
	Bells.aim(m, 0, p.foot)
	var ci: CasterInput = m.inputs[0]
	ci.press(1 - ci.wand_hand())
	var up := await _toll(m, p, [0])
	var hits := Bells.rows(m, "hazard")
	print("   ward ", DuelWard.of(w).state(), " up ", up)
	t.check(hits.size() == 1 and 0 not in hits[0].victims and float(up[0]) < 1.0, "a raised Ward keeps the thrower on the floor")
	await Kit.close(self, m)


## The rule of the plan: a gag never adds more than 0.2 s from the contact to standing against the plain throw.
func test_ringing_it_keeps_him_down_no_longer() -> void:
	var down := {}
	for on: bool in [false, true]:
		Bells.gag("body_bell", on)
		var m := _room()
		var p := Bells.bell(m)
		await Bells.stand(self, m, p, 0, 1)
		var slams := []
		m.court.knock.slammed.connect(func(_f, _h, _t): slams.append(m.clock))
		t.check(await Bells.lift(self, m, 0, 1), "gripped")
		var f := m.wizard(1).f
		var stood := INF
		for tick in 700:
			Bells.aim(m, 0, p.foot, 1)
			await Kit.steps(self, 1)
			if not slams.is_empty() and f.state == "stand":
				stood = m.clock
				break
		t.check(slams.size() == 1 and is_finite(stood) and f.alive, "slammed once and up again")
		t.eq(Bells.rows(m, "body_bell").size(), int(on), "bell")
		down[on] = stood - float(slams[0]) if not slams.is_empty() else INF
		await Kit.close(self, m)
	Bells.gag("body_bell", true)
	print("   contact to standing: plain %.3f s, with the bell %.3f s" % [down[false], down[true]])
	t.check(float(down[true]) - float(down[false]) <= 0.2, "no more than 0.2 s longer")


func test_a_guest_in_the_middle_sees_the_same_countdown() -> void:
	var m := _room(4)
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	await Kit.steps(self, 40)
	var pose := Pose.new()
	var sent := pose.capture(m)
	var due: float = p.due
	var left := due - m.clock
	await Kit.close(self, m)
	m = _room(4, true)
	pose.freeze(m, 1)
	await Kit.steps(self, 4)
	p = Bells.bell(m)
	t.check(m.court.knock.slammed.get_connections().is_empty(), "a guest rings nothing himself")
	t.check(pose.apply(m, bytes_to_var(var_to_bytes(sent))), "the packet of today carries it")
	t.check(p.state == m.court.relics.ACTIVE and p.owner == -1 and absf(p.due - due) < 0.001 and left > 0.5, "the same countdown, %.2f s left" % left)
	await Kit.close(self, m)


## The meter of the plan (tests/fun_meter.gd) on a throw we know: it must count what we just saw, once.
func test_the_meter_counts_this_throw_once() -> void:
	var m := _room()
	var meter: Node = preload("res://tests/fun_meter.gd").attach(m)
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	await _toll(m, p, [])
	for tick in 500:
		await Kit.steps(self, 1)
		if m.wizard(1).f.state == "stand":
			break
	var r: Dictionary = meter.report()
	print("   ", r)
	for what in ["grips", "throws", "slams", "bells_by_body", "falls"]:
		t.eq(r[what], 1, what)
	for what in ["bells_by_spell", "second_beats", "body_into_body", "kos", "casts", "pulses"]:
		t.eq(r[what], 0, what)
	t.eq(r.bell_victims, 2, "both of them")
	t.check(r.seats[1].lost_s > 1.0 and r.seats[1].worst10_s == r.seats[1].lost_s and r.seats[0].lost_s == 0.0, "the thrown one has no control for a while, his thrower keeps his")
	# The worst ten seconds are ten at most, however long somebody lies there.
	m.wizard(1).f.fall(60.0, true)
	m.wizard(1).f.limp = true
	await Kit.steps(self, 1500)
	r = meter.report()
	t.check(r.seats[1].worst10_s <= 10.0 and r.seats[1].worst10_s > 9.0 and r.seats[1].lost_s > 12.0, "a window of ten seconds: %s" % r.seats[1])
	await Kit.close(self, m)


func test_the_bell_swings_from_rest_and_calmly_when_asked() -> void:
	t.check(absf(View.swing(0.0, false)) < 0.0001, "no jump at the blow")
	var most := 0.0
	var calm := 0.0
	var step := 0.0
	for i in 150:
		var s := i / 120.0
		most = maxf(most, absf(View.swing(s, false)))
		calm = maxf(calm, absf(View.swing(s, true)))
		step = maxf(step, absf(View.swing(s + 1.0 / 120.0, false) - View.swing(s, false)))
	t.check(rad_to_deg(most) > 12.0 and rad_to_deg(calm) <= 5.0 and rad_to_deg(step) < 2.0, "a big swing, a small one with reduced motion, no flicker")
