extends "res://tests/duel_a_kit.gd"
## Ring the bell with a thrown wizard (docs/plans/fun_plan_he.md, build 3). The bell tolls for nobody, so the thrower flies
## too; whoever is still under the no-juggling guard is only nudged; every old answer to a bell still answers this one.

const Kit := preload("res://tests/duel_c_kit.gd")
const Bells := preload("res://tests/bell_throw_kit.gd")
const Pose := preload("res://scripts/duel/duel_pose.gd")
const Print := preload("res://scripts/ordan/maps/bell_print.gd")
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


func _voxels(f: Fighter) -> int:
	var n := 0
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing:
			n += part.alive.count(1)
	return n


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
	t.check(p.blow != Vector3.ZERO and p.owner == -1 and p.state == r.ACTIVE, "the bell is nobody's")
	t.check(p.blow.dot(-Bells.inward(p)) > 0.9 * float(row[0].speed) and absf(p.blow.length() - float(row[0].speed)) < 0.01, "it knows which way and how hard he came")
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
	t.check(p.state == r.SPENT and p.blow == Vector3.ZERO, "spent, and the mark went with it")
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
	t.check(p.state == r.READY and p.blow == Vector3.ZERO and p.due == 0.0, "drowned before the second toll")
	await Kit.steps(self, 170)
	t.check(Bells.rows(m, "hazard").is_empty(), "nobody is thrown")
	# The same bell, rung by a spell afterwards, is today's bell: it spares its ringer, whatever happened to it before.
	m.wizard(0).f.teleport(p.foot + Bells.inward(p) * 2.0, true)
	m.wizard(1).f.teleport(p.foot + Bells.inward(p) * 2.6 + Bells.inward(p).cross(Vector3.UP) * 1.2, true)
	await Kit.steps(self, 5)
	t.check(r.contact(p.body, "air", 0) and p.blow == Vector3.ZERO and p.owner == 0, "primed by a spell")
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
	if p.face <= 0.0:
		p.face = 1.5     # (whether his head meets the bronze hangs on how he tumbles; what is asked here is what the packet carries)
	var pose := Pose.new()
	var sent := pose.capture(m)
	var due: float = p.due
	var left := due - m.clock
	var blow: Vector3 = p.blow
	var face: float = p.face
	await Kit.close(self, m)
	m = _room(4, true)
	pose.freeze(m, 1)
	await Kit.steps(self, 4)
	p = Bells.bell(m)
	t.check(m.court.knock.slammed.get_connections().is_empty(), "a guest rings nothing himself")
	t.check(pose.apply(m, bytes_to_var(var_to_bytes(sent))), "the packet of today carries it")
	t.check(p.state == m.court.relics.ACTIVE and p.owner == -1 and absf(p.due - due) < 0.001 and left > 0.5, "the same countdown, %.2f s left" % left)
	t.check(blow.length() > 2.4 and p.blow.distance_to(blow) < 0.001, "and the same blow: %s" % blow)
	t.check(face > 0.0 and absf(p.face - face) < 0.001, "and the same print of a face, %.2f m up" % face)
	# Nothing a crooked packet says about the blow gets in.
	var r: Variant = m.court.relics
	var good: PackedFloat32Array = r.capture()
	t.check(r.valid(good), "its own table is a good one")
	for back in [1, 2, 3]:
		for bad: float in [NAN, INF, 40.0]:
			var values := good.duplicate()
			values[values.size() - back] = bad
			t.check(not r.valid(values), "refused: %s, %d from the end" % [bad, back])
	t.check(not r.valid(good.slice(0, good.size() - r.BELL_ROW)), "and a table without it")
	await Kit.close(self, m)


## Whom his parts pass through that is not himself.
func _passes(f: Fighter) -> Array:
	var out := []
	for q: VoxelPart in f.parts:
		if is_instance_valid(q) and not q.severed:
			out.append_array(q.get_collision_exceptions().filter(func(o): return is_instance_valid(o) and not (o is VoxelPart and o.fighter == f)))
	return out


## The last round of the match ends between its two tolls. It does not hang there in mid-swing under the result: it tolls and
## comes apart in its own time, and throws nobody (the round is decided). Who rang it is held by nothing, passes through nothing
## and is on his feet.
func test_the_match_ends_between_its_tolls() -> void:
	var m := _room(2, false, {"max_rounds": 1})
	var r: Variant = m.court.relics
	var p := Bells.bell(m)
	var view: Variant = View.new()
	p.body.add_child(view)
	view.setup("bell", p.radius)
	p.view = view
	await Bells.stand(self, m, p, 0, 1)
	var f := m.wizard(1).f
	var before := _passes(f)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	var rang := m.clock
	await Kit.steps(self, 24)
	m.clock = m.round_s() - 0.001          # (the very last moment: the packet has to carry what comes after it)
	p.due = m.clock + Tuning.f("relics.guard_s") - 0.2
	m.court.rules.time_up()
	await Kit.steps(self, 2)
	t.check(p.state == r.ACTIVE and m.phase in ["over", "match_over"], "over, and the bell is between its tolls")
	var spent := -1.0
	var up := -1.0
	var high := -INF
	var carried := true
	for tick in 600:
		await Kit.steps(self, 1)
		carried = carried and r.valid(r.capture())
		if spent < 0.0 and p.state == r.SPENT:
			spent = tick / 120.0
		if spent >= 0.0 and tick / 120.0 < spent + 0.2:
			high = maxf(high, Knockback.com_velocity(m.wizard(0).f).y)
		if view.active:
			view.update_effect(p.state, p.due - r.now(), p.duration)
		if up < 0.0 and f.state == "stand":
			up = tick / 120.0
	print("   after the end: second toll at %.2f s, he stands at %.2f s, his thrower rose at %.2f m/s" % [spent, up, high])
	t.check(m.phase == "match_over" and absf(spent - (Tuning.f("relics.guard_s") - 0.2)) < 0.06, "it tolls in its own time")
	t.check(is_instance_valid(view._wreck) and not view.active and not view._base.visible, "it has come apart and its gold is gone")
	t.check(high < 0.5 and Bells.rows(m, "hazard").is_empty(), "and throws nobody any more")
	t.check(carried, "every row of it is a good one for a guest")
	t.check(up >= 0.0 and up + 0.2 <= 3.41 and f.state == "stand", "he is on his feet")
	var knock: Knockback = m.court.knock
	t.check(not knock.gripped(f) and not knock.flights.has(f.get_instance_id()) and not knock.risers.has(f.get_instance_id()), "held by nothing, in no flight")
	t.eq(_passes(f), before, "and passes through nothing he did not before")
	await Kit.close(self, m)


## A guest hears no more of the host once the match is over: his bell comes to its end by itself, and a row that is a moment
## late does not ring it again.
func test_a_guests_bell_comes_to_its_end() -> void:
	var m := _room()
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	await Kit.steps(self, 40)
	var sent: PackedFloat32Array = m.court.relics.capture()
	var clock := m.clock
	await Kit.close(self, m)
	m = _room(2, true)
	m.clock = clock
	p = Bells.bell(m)
	var r: Variant = m.court.relics
	r.restore(sent)
	t.check(p.state == r.ACTIVE, "rung here too")
	m._set_phase("over")
	await Kit.steps(self, 30)
	t.check(p.state == r.ACTIVE, "not before its time")
	m._set_phase("match_over")
	await Kit.steps(self, 110)
	t.check(p.state == r.SPENT, "it has come apart")
	r.restore(sent)
	t.check(p.state == r.SPENT, "and stays so")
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
	await Kit.steps(self, 110)         # (a moment is looked at for LOOK_S before it is written down)
	var r: Dictionary = meter.report()
	print("   ", r)
	for what in ["grips", "throws", "slams", "bells_by_body", "falls"]:
		t.eq(r[what], 1, what)
	for what in ["bells_by_spell", "second_beats", "body_into_body", "kos", "casts", "pulses"]:
		t.eq(r[what], 0, what)
	t.eq(r.bell_victims, 2, "both of them")
	# One throw, one thing to laugh at, with everything it had in it; his thrower was looking.
	t.eq([r.moments.wall, r.moments.bell_body], [[1, 1, 1], [1, 1, 1]], "seen by the other one")
	t.check(r.moments.bell_launch[0] == 2 and r.moments.bell_launch[1] >= 1, "the bell's own throw: %s" % [r.moments.bell_launch])
	t.check(r.chains.size() >= 1 and r.chains[0].contains("wall+bell_body"), "one moment, not three: %s" % [r.chains])
	t.check(r.seats[1].lost_s > 1.0 and r.seats[1].worst10_s == r.seats[1].lost_s and r.seats[0].lost_s == 0.0, "the thrown one has no control for a while, his thrower keeps his")
	# The worst ten seconds are ten at most, however long somebody lies there.
	m.wizard(1).f.fall(60.0, true)
	m.wizard(1).f.limp = true
	await Kit.steps(self, 1500)
	r = meter.report()
	t.check(r.seats[1].worst10_s <= 10.0 and r.seats[1].worst10_s > 9.0 and r.seats[1].lost_s > 12.0, "a window of ten seconds: %s" % r.seats[1])
	await Kit.close(self, m)


## It does not count what nobody would have seen: the same throw behind his thrower's back, a nudge, a tile under a man.
func test_the_meter_leaves_out_what_nobody_sees() -> void:
	var m := _room()
	var meter: Node = preload("res://tests/fun_meter.gd").attach(m)
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.lift(self, m, 0, 1), "gripped")
	# (He looks the other way from the moment the man flies.)
	for tick in 330:
		if m.court.knock.gripped(m.wizard(1).f):
			Bells.aim(m, 0, p.foot, 1)
		else:
			m.cams[0].yaw = Bells.yaw_to(p.foot, m.wizard(0).f.torso.global_position)
		await Kit.steps(self, 1)
	var r: Dictionary = meter.report()
	t.eq(r.slams, 1, "it happened")
	t.eq(r.moments.wall, [1, 1, 0], "and nobody saw it")
	t.check(not r.chains.any(func(c): return c.contains("wall")), "so it is no moment")
	meter._moment("pulse", 0, -1, 0.5)
	await Kit.steps(self, 110)
	r = meter.report()
	t.check(r.moments.pulse[0] == 1 and r.moments.pulse[1] == 0, "a push that moved nobody: %s" % [r.moments.pulse])
	var tile := m.court.block_at(m.wizard(0).f.torso.global_position, ["floor"])
	if tile != null:
		m.court.knock.impact.emit(m.wizard(0).f, tile, 90.0)
		t.eq(meter.report().props_hit, r.props_hit, "a tile of the floor is no prop")
	await Kit.close(self, m)


## The same place at the bell, the same throw, from every seat at another one and at every bell: nobody has a better bell, or
## a luckier body. (Each in a room of its own. The numbers are the referee's; the last bits are the solver's.)
func test_it_is_the_same_for_every_seat_and_every_bell() -> void:
	var speeds := []
	var steps := []
	for seat in 4:
		var m := _room(4)
		var bells: Array = m.court.relics.props.filter(func(q): return q.kind == "bell")
		t.eq(bells.size(), 4, "one at the head of each street")
		var p: Dictionary = bells[seat]
		t.check(absf(p.foot.length() - bells[0].foot.length()) < 0.001, "as far from the middle as the others")
		var victim := (seat + 1) % 4
		await Bells.stand(self, m, p, seat, victim)
		var rang := await Bells.throw_at(self, m, p, seat, victim)
		t.check(rang >= 0, "seat %d throws seat %d and it rings" % [seat, victim])
		var row: Array = Bells.rows(m, "body_bell")
		if rang >= 0 and t.check(row.size() == 1 and row[0].slot == victim and row[0].thrower == seat, "his name, and his thrower's"):
			speeds.append(float(row[0].speed))
			var skin := _voxels(m.wizard(victim).f)
			await Kit.steps(self, 24)
			var marks: Array = m.court.knock.crash.log.filter(func(e): return e.f == m.wizard(victim).f and e.thing == p.body.get_instance_id())
			var gone := 0
			for e: Dictionary in marks:
				gone += int(e.took)
			print("   seat %d: %.2f m/s, %s, %d voxels at the bronze (all of him %d fewer), face %.2f m up" % [seat, row[0].speed, marks.map(func(e): return "%s %.1f m/s %d vox" % [e.part, e.speed, e.took]), gone, skin - _voxels(m.wizard(victim).f), p.face])
			t.check(gone > 0 and marks.all(func(e): return e.kind == "metal"), "the bronze takes voxels where he met it")
			t.check(marks.all(func(e): return e.at.distance_to(p.body.position + Vector3.UP * e.at.y) < 1.25), "at the bell and nowhere else")
			steps.append(rang)
			var up := await _toll(m, p, [seat])
			t.check(float(up[seat]) > 2.0, "seat %d flies for it" % seat)
			var hits := Bells.rows(m, "hazard").filter(func(e): return e.kind == "bell")
			t.check(hits.size() == 1 and seat in hits[0].victims and victim in hits[0].victims and hits[0].victims.size() == 2, "those two and nobody else: %s" % [hits.map(func(h): return h.victims)])
		await Kit.close(self, m)
	print("   speeds %s, steps %s" % [speeds, steps])
	if speeds.size() == 4:
		# (How his limbs hang as he meets it is the moment's own and takes up to a third of the speed; whether, when and
		# what the bell answers is not.)
		t.check(speeds.min() > 1.5 * 2.4 and steps.max() - steps.min() <= 12, "well over what rings it, after the same time")


## He met it with his body and comes down at its foot: off the bronze, on the floor, not hung on it and not under it.
func test_he_drops_off_it() -> void:
	var m := _room()
	var p := Bells.bell(m)
	await Bells.stand(self, m, p, 0, 1)
	t.check(await Bells.throw_at(self, m, p, 0, 1) >= 0, "rung")
	var f := m.wizard(1).f
	var fell := -1
	for tick in 110:
		await Kit.steps(self, 1)
		if fell < 0 and f.torso.global_position.y - f.ground_level < 0.55:
			fell = tick
	var gap: float = (f.torso.global_position - (p.foot as Vector3)).slide(Vector3.UP).length()
	print("   at its foot after %.2f s, %.2f m from its middle, %.2f m up at 0.9 s" % [fell / 120.0, gap, f.torso.global_position.y])
	t.check(fell >= 0, "down on the floor before the bell answers")
	t.check(gap > 0.72 and gap < 2.4, "beside it")
	await Kit.close(self, m)


func test_the_bell_swings_from_rest_and_calmly_when_asked() -> void:
	t.check(absf(View.swing(0.0, false, 1.0)) < 0.0001, "no jump at the blow")
	var most := {}
	for force: float in [-1.0, 0.0, 0.5, 1.0]:
		most[force] = 0.0
		for i in 150:
			most[force] = maxf(most[force], rad_to_deg(absf(View.swing(i / 120.0, false, force))))
	var calm := 0.0
	var step := 0.0
	for i in 150:
		var s := i / 120.0
		calm = maxf(calm, absf(View.swing(s, true, 1.0)))
		step = maxf(step, absf(View.swing(s + 1.0 / 120.0, false, 1.0) - View.swing(s, false, 1.0)))
	t.check(most[1.0] > most[0.5] and most[0.5] > most[0.0] and most[0.0] > 4.0 and most[1.0] > 2.0 * most[0.0], "harder, wider: %s" % most)
	t.eq(most[-1.0], most[0.0], "a spell sways it as the softest body does")
	t.check(rad_to_deg(calm) <= 6.5 and rad_to_deg(step) < 2.5, "a small one with reduced motion, no flicker")
	# Its mouth goes the way he drove it, whichever way the bell itself is turned.
	var stand := Node3D.new()
	add_child(stand)
	stand.rotation.y = 0.7
	var view: Variant = View.new()
	stand.add_child(view)
	view.setup("bell", 4.5)
	view.change(1, 0)
	view.shove(Vector3(3, 0, 4), 1.0)
	view.update_effect(1, 1.25 - 0.14, 1.25)
	var mouth: Vector3 = view._shell.global_transform * (Vector3.DOWN * 0.9) - view._shell.global_position
	t.check(mouth.slide(Vector3.UP).normalized().dot(Vector3(0.6, 0, 0.8)) > 0.99, "away from him first: %s" % mouth)
	stand.queue_free()


## Its own second toll takes it apart: in pieces that fall and lie there, not gone in a blink; only drawn, so nobody feels
## them; and gone again when the bell stands again.
func test_it_comes_apart_and_nobody_feels_the_pieces() -> void:
	var m := _room()
	var r: Variant = m.court.relics
	var p := Bells.bell(m)
	m.wizard(0).f.teleport(p.foot + Bells.inward(p) * 7.0, true)
	m.wizard(1).f.teleport(p.foot + Bells.inward(p) * 1.3, true)
	var view: Variant = View.new()
	p.body.add_child(view)
	view.setup("bell", p.radius)
	p.view = view
	await Kit.steps(self, 40)
	t.check(r.contact(p.body, "air", 1), "rung by the man beside it, whom it spares")
	while p.state == r.ACTIVE:
		await Kit.steps(self, 1)
	var wreck: Node3D = view._wreck
	if not t.check(is_instance_valid(wreck) and wreck.pieces.size() >= 14, "in big pieces"):
		await Kit.close(self, m)
		return
	var most := 0.0
	for tick in 420:
		await Kit.steps(self, 1)
		most = maxf(most, Knockback.com_velocity(m.wizard(1).f).slide(Vector3.UP).length())
	print("   beside it: moved at most at %.3f m/s; heights %s" % [most, wreck.pieces.values().map(func(q): return snappedf(q.global_position.y, 0.01))])
	t.check(most < 0.35, "they fall round him, he stands")
	for key: String in wreck.pieces:
		var q: RigidBody3D = wreck.pieces[key]
		t.check(q.collision_layer == 0, "nothing in the world meets it")
		t.check(q.global_position.y < 1.2 and q.global_position.y > -0.05 and q.linear_velocity.length() < 0.3, "%s lies: %s at %.2f m/s" % [key, q.global_position, q.linear_velocity.length()])
	t.check(wreck.rang, "the clapper came down last, and was heard")
	r._stage(p, r.READY, 0.0, -1)
	await Kit.steps(self, 2)
	t.check(not is_instance_valid(wreck) and view._base.visible, "it stands again and they are gone")
	await Kit.close(self, m)


## The burst's gold does not hide who lies at the bell: on the watcher's side it is thin and low, on the far side as before.
func test_the_burst_does_not_hide_him_from_the_watcher() -> void:
	var stand := Node3D.new()
	add_child(stand)
	stand.rotation.y = 0.7
	var watcher := Camera3D.new()
	add_child(watcher)
	var view: Variant = View.new()
	stand.add_child(view)
	view.setup("bell", 4.5)
	view.change(1, 0)
	view.change(2, 1)
	for side: Vector3 in [Vector3(4, 1.5, 1), Vector3(-2, 1.5, -5)]:
		watcher.global_position = side
		watcher.make_current()
		view.update_effect(2, Tuning.f("relics.rearm_s") - 0.1, 1.25)     # (a headless mesh cannot be read back: the shares it uses)
		var eye: Vector3 = view._eye_side()
		t.check((stand.global_basis * eye).dot(side.slide(Vector3.UP).normalized()) > 0.99, "it knows where he looks from")
		var near := 0
		for i in view.COUNT:
			var a: float = TAU * i / float(view.COUNT)
			var dir := Vector3(cos(a), 0, sin(a))
			var share: float = view.burst_share(i, dir, eye)
			t.check(share == 1.0 if dir.dot(eye) < view.NEAR_COS else share <= 0.4, "low before him, whole behind: %.2f" % share)
			near += int(share > 0.0 and share < 1.0)
		t.check(near >= 4, "and still a ring all round: %d low ones" % near)
	t.eq(view.burst_share(1, Vector3.RIGHT, Vector3.ZERO), 1.0, "nobody looks: all of it")
	watcher.free()
	stand.free()


## Head first: his face stays in the bronze on the side he came from, no gold in front of it, and comes off as a plate of its
## own. Back or boots first, or rung by a spell: no face.
func test_a_face_is_left_in_the_bronze_by_a_head_only() -> void:
	var r: Variant = preload("res://scripts/ordan/maps/arena_relics.gd")
	var m := _room()
	var p := Bells.bell(m)
	var f: Fighter = m.wizard(1).f
	f.teleport(p.foot + Bells.inward(p) * 1.6, true)
	await Kit.steps(self, 20)
	t.eq(r._face_first(f, p), 0.0, "upright, his head is no nearer than he is")
	await Kit.close(self, m)
	for face: float in [0.0, 1.2, 1.45]:
		var stand := Node3D.new()
		add_child(stand)
		stand.rotation.y = 0.7
		var view: Variant = View.new()
		stand.add_child(view)
		view.setup("bell", 4.5)
		view.change(1, 0)
		view.shove(Vector3(3, 0, 4), 0.6, face)
		var from := Vector3(-0.6, 0, -0.8)
		view.update_effect(1, 1.25 - 0.05, 1.25)
		t.check(not is_instance_valid(view._face) or not view._face.visible, "not before he is there")
		var here := stand.global_basis.inverse() * from
		t.check(view.keeps_clear(-here, 0.05), "and nothing over the blow itself")
		view.update_effect(1, 1.25 - 0.6, 1.25)
		t.check(view.keeps_clear(here, 0.6) and not view.keeps_clear(-here, 0.6) and not view.keeps_clear(here.cross(Vector3.UP), 0.6), "the warning rises, not in front of him")
		t.eq(is_instance_valid(view._face) and view._face.visible, face > 0.0, "a face for a head, none without")
		if face > 0.0:
			var box := AABB()
			for row: Array in Print._wrapped(here, face)._blocks:
				box = AABB(row[0].origin, Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(row[0].origin)
			var mid := box.get_center()
			t.check(mid.slide(Vector3.UP).normalized().dot(here) > 0.95 and absf(mid.y - face) < 0.05 and box.size.y > 0.4, "on the side he came from, as high as his head was: %s" % mid)
			t.check(mid.dot(here) > 0.25 and mid.dot(here) < 0.75, "on the bronze, not in the air before it: %.2f m out" % mid.dot(here))
		view.change(2, 1)
		t.eq(view._wreck.pieces.has("face"), face > 0.0, "and the plate with it falls out")
		t.check(not is_instance_valid(view._face) or view._face.is_queued_for_deletion(), "off the bell")
		stand.queue_free()


## Heard as hard as he hit; a bell rung by a spell sounds as it always did.
func test_a_harder_blow_is_louder() -> void:
	var r: Variant = preload("res://scripts/ordan/maps/arena_relics.gd")
	t.check(r.force(Vector3.RIGHT * 2.4) < 0.001 and r.force(Vector3.RIGHT * 12.0) == 1.0, "from the slam's threshold up")
	t.check(r.force(Vector3.RIGHT * 5.0) > r.force(Vector3.RIGHT * 3.5), "more of it for more speed")
	t.check(r.toll_db(Vector3.RIGHT * 10.0) - r.toll_db(Vector3.RIGHT * 4.6) >= 6.0, "a difference one can hear")
	# As hard as a man is really thrown today (party.smash): the hardest throw is the loudest, and the middle is still under it.
	var throw: Array = Tuning.value("party.smash").throw_mps
	t.check(r.force(Vector3.RIGHT * float(throw[3])) == 1.0 and r.force(Vector3.RIGHT * 7.0) < 0.7 and r.force(Vector3.RIGHT * float(throw[2])) < 0.35, "light, middling and hardest are three")
	t.eq(r.toll_db(Vector3.ZERO), 0.0, "a spell's toll is the old one")


## The deepest crash wound square on his spine leaves him his legs: thrown into a thing he always gets up again.
func test_no_crash_cuts_his_cord() -> void:
	var m := _room()
	var f: Fighter = m.wizard(1).f
	await Kit.steps(self, 20)
	var crash: Variant = m.court.knock.crash
	for up: float in [-0.12, 0.0, 0.12]:
		for way: float in [1.0, -1.0]:
			crash._wound(f, f.torso, {"speed": 10.0, "kind": "metal", "thing": 0, "at": Vector3(0, up, -0.1 * way), "n": Vector3(0, 0, way)}, {"budget": 200.0, "smash": {}})
	var gone := 0
	var cord := 0
	for i in f.torso.alive.size():
		gone += int(not f.torso.alive[i])
		cord += int(not f.torso.alive[i] and f.torso.organ[i] == Anatomy.SPINE)
	print("   %d voxels of his trunk, %d of them of the cord, legs by the cord %.2f" % [gone, cord, f.cord_legs])
	t.check(gone > 200 and cord > 0 and f.cord_legs == 1.0 and f.cord_arms == 1.0, "deep in his back and belly, and he has his legs")
	await Kit.close(self, m)
