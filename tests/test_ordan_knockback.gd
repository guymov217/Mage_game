extends Node
## Every hit knocks the victim back, by the spell's power and by blasts (Guy's order; docs/tech/knockback.md;
## scripts/spells/knockback.gd). HitEvents built by hand (as the P3-1 suites do: the spells that make them are P3-2) through
## the real path (HitQueue -> SpellHits.apply -> Knockback.on_hit + Fighter.apply_hit; HitQueue.push_area ->
## Knockback.on_blast), on the real wizard body (59.3 kg), in the courtyard, on open ground (x = 6, along +z: 13 m clear).
## The tiers land in their target distances (docs/tech/knockback.md 2.4); a blast throws away from its centre with falloff;
## air and water push more than their damage; the Ward halves it; in the air he flies further; an off-centre hit turns him;
## the caps hold (nobody leaves the courtyard); a thrown wizard breaks what he flies into; the dead are pushed as ragdolls;
## telekinesis grips before it throws; no juggling; the same push every run.

var t

const OPEN := Vector3(6.0, 0.0, -5.5)   # (open ground: the push along +z has 13 m of courtyard ahead)
const AHEAD := Vector3(0, 0, 1)


func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _court() -> Courtyard:
	var c := Courtyard.new()
	add_child(c)
	c.build(true)
	return c


func _done(c: Node) -> void:
	Knockback.ward_check = Callable()
	c.queue_free()
	Physique.forced = ""


## A wizard at `at` facing along -`ahead` (the push comes from in front of him), settled a second.
func _wiz(c: Courtyard, at: Vector3, ahead := AHEAD) -> Fighter:
	var w := Wizard.spawn(c, at, at - ahead * 10.0, Color(0.4, 0.2, 0.2), 1, "fire", "Victim", "adept")
	await _steps(120)
	return w.f


func _gone(w: Fighter) -> void:
	if Combat.current != null:
		Combat.current.fighters.erase(w)
	w.get_parent().queue_free()
	await _steps(4)


## A bolt of `J` N s of `school` on `part` of `f`, flying along `dir`.
func _bolt(c: Courtyard, f: Fighter, part: VoxelPart, J: float, school: String, dir := AHEAD, side := Vector3.ZERO) -> HitEvent:
	var ev := HitEvent.new()
	ev.school = school
	ev.kind = "blunt"
	ev.velocity = dir * 22.0
	ev.mass_kg = J / 22.0
	ev.point = part.global_position - dir * (maxf(part.half_ext.x, part.half_ext.z) + 0.01) + side
	c.hits.push(ev, f, part)
	return ev


## Follows `f` for `secs`: the trunk's travel (peak and end, horizontal), the feet's, time in the air, the most upward and
## horizontal speed, the most yaw, and whether he went down.
func _follow(f: Fighter, secs: float) -> Dictionary:
	var tor := f.torso
	var p0 := tor.global_position
	var feet0 := _feet(f)
	var fwd0 := tor.global_transform.basis.z
	var r := {"peak": 0.0, "air_s": 0.0, "vy": 0.0, "vh": 0.0, "yaw": 0.0, "down": false, "down_at": -1.0, "rose": false, "min_x": INF, "max_x": -INF, "min_z": INF, "max_z": -INF, "up": 0.0}
	var n := int(secs * 120.0)
	for i in n:
		await get_tree().physics_frame
		if not is_instance_valid(tor):
			break
		var p := tor.global_position
		var dh := Vector2(p.x - p0.x, p.z - p0.z).length()
		r.peak = maxf(float(r.peak), dh)
		r.up = maxf(float(r.up), p.y - p0.y)
		var v := tor.linear_velocity
		r.vy = maxf(float(r.vy), v.y)
		r.vh = maxf(float(r.vh), Vector2(v.x, v.z).length())
		var fz := tor.global_transform.basis.z
		r.yaw = maxf(float(r.yaw), absf(rad_to_deg(Vector2(fwd0.x, fwd0.z).angle_to(Vector2(fz.x, fz.z)))))
		var low := INF
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				low = minf(low, q.global_position.y - q.half_ext.length())
				r.min_x = minf(float(r.min_x), q.global_position.x)
				r.max_x = maxf(float(r.max_x), q.global_position.x)
				r.min_z = minf(float(r.min_z), q.global_position.z)
				r.max_z = maxf(float(r.max_z), q.global_position.z)
		if low > 0.05:
			r.air_s = float(r.air_s) + 1.0 / 120.0
		if f.state == "down" and not r.down:
			r.down = true
			r.down_at = float(i + 1) / 120.0
		if r.down and (f.state == "stand" or f.state == "rising"):
			r.rose = true
	var p1 := tor.global_position
	r.end = Vector2(p1.x - p0.x, p1.z - p0.z).length()
	r.along = (p1 - p0).dot(AHEAD)
	r.feet = Vector2(_feet(f).x - feet0.x, _feet(f).z - feet0.z).length()
	r.moved = p1 - p0
	return r


func _feet(f: Fighter) -> Vector3:
	var s := Vector3.ZERO
	var k := 0
	for nm in ["shinL", "shinR"]:
		var sh: VoxelPart = f.by_name.get(nm)
		if sh != null and not sh.severed:
			s += sh.global_position
			k += 1
	return s / maxf(1.0, float(k))


func _last(c: Courtyard, f: Fighter) -> Dictionary:
	for i in range(c.knock.record.size() - 1, -1, -1):
		if is_same(c.knock.record[i].f, f):
			return c.knock.record[i]
	return {}


# ------------------------------------------------------------------------------------------------ tiers

## A small bolt rocks him (a sway, feet planted, never down); a medium one staggers him a step back on his own legs (still
## standing); a great charged one takes him off his feet and sends him flying, and he gets up again. The push grows with
## the momentum (size and charge are in it).
func test_tiers_small_rocks_medium_staggers_great_throws() -> void:
	var c := _court()
	var out := {}
	for k in [["small", 0.5 * 1.0 * 22.0 * 1.15], ["medium", 0.5 * 1.8 * 30.0 * 1.15], ["great", 0.5 * 3.2 * 30.0 * 2.875]]:
		var f := await _wiz(c, OPEN)
		_bolt(c, f, f.torso, float(k[1]), "fire")
		var r := await _follow(f, 3.5 if k[0] == "great" else 2.0)
		r.tier = int(_last(c, f).get("tier", -1))
		out[k[0]] = r
		await _gone(f)
	var s: Dictionary = out.small
	var m: Dictionary = out.medium
	var g: Dictionary = out.great
	print("   knockback tiers: small %s / medium %s / great %s" % [_fmt(s), _fmt(m), _fmt(g)])
	t.eq(s.tier, Knockback.ROCK, "a small bolt is a rock")
	t.check(float(s.peak) >= 0.03 and float(s.peak) <= 0.15 and float(s.feet) < 0.12 and not s.down, "a small bolt rocks him: trunk 3-15 cm (%.3f), feet stay (%.3f), never down" % [s.peak, s.feet])
	t.eq(m.tier, Knockback.STAGGER, "a medium bolt is a stagger")
	t.check(float(m.end) >= 0.3 and float(m.end) <= 0.9 and float(m.feet) >= 0.15 and not m.down, "a medium bolt staggers him a step: 0.3-0.9 m (%.2f), his feet stepped (%.2f), still standing" % [m.end, m.feet])
	t.eq(g.tier, Knockback.FLY, "a great charged bolt is a throw")
	t.check(bool(g.down) and float(g.down_at) <= 0.1 and float(g.air_s) >= 0.4 and float(g.peak) >= 3.0 and float(g.peak) <= 9.0,
		"a great charged bolt sends him flying: down at %.2f s, %.2f s in the air, %.2f m" % [g.down_at, g.air_s, g.peak])
	t.check(bool(g.rose), "and he gets up again (rising on Wrecksmith's own rise)")
	t.check(float(s.peak) < float(m.peak) and float(m.peak) < float(g.peak), "the push grows with the momentum (%.2f < %.2f < %.2f)" % [s.peak, m.peak, g.peak])
	t.check(float(g.along) > 0.9 * float(g.end), "along the spell's way (%.2f of %.2f)" % [g.along, g.end])
	_done(c)


func _fmt(r: Dictionary) -> String:
	return "peak %.2f end %.2f feet %.2f air %.2f down %s yaw %.0f" % [r.peak, r.end, r.feet, r.air_s, r.down, r.yaw]


## In the air he flies further (DESIGN "קפיצה": "Bolt שפוגע בך באוויר מעיף אותך רחוק יותר"): the same medium bolt, standing
## and a quarter second into a jump.
func test_airborne_flies_further() -> void:
	var c := _court()
	var d := []
	for jump in [false, true]:
		var f := await _wiz(c, OPEN)
		if jump:
			var w: Wizard = f.get_parent()
			w._stance["jump"] = true
			await _steps(2)
			w._stance.erase("jump")
			await _steps(28)
			t.check(f.in_air(), "a quarter second into the jump he is in the air")
		_bolt(c, f, f.torso, 0.5 * 1.8 * 30.0 * 1.15, "fire")
		var r := await _follow(f, 2.5)
		d.append(r.end)
		if jump:
			t.check(absf(float(_last(c, f).P) - KnockbackModel.hit_P(31.05, 1.15, true)) < 0.02, "his push is x air_k in the air (%s)" % _last(c, f).P)
		await _gone(f)
	print("   knockback in the air: standing %.2f m, in a jump %.2f m" % [d[0], d[1]])
	t.check(float(d[1]) >= 1.4 * float(d[0]), "in the air he flies further (%.2f vs %.2f standing)" % [d[1], d[0]])
	_done(c)


# ------------------------------------------------------------------------------------------------ blasts

## A Burst (24 N s, r 2.4 m) amid three wizards at 0.5, 1.5 and 3 m: each is thrown away from its centre, the near one
## knocked down, the middle one staggered, the far one (outside r) untouched; the push falls off with distance.
func test_blast_throws_away_from_its_centre_with_falloff() -> void:
	var c := _court()
	var centre := Vector3(6.5, 1.0, 1.5)
	var specs := [[0.5, Vector3(0, 0, -1)], [1.5, Vector3(1, 0, 0)], [3.0, Vector3(0, 0, 1)]]
	var fs := []
	for sp: Array in specs:
		var at: Vector3 = Vector3(centre.x, 0.0, centre.z) + (sp[1] as Vector3) * float(sp[0])
		var w := Wizard.spawn(c, at, centre, Color(0.4, 0.2, 0.2), 1, "fire", "Victim", "adept")
		fs.append(w.f)
	await _steps(120)
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.kind = "blunt"
	ev.point = centre
	ev.radius_m = 2.4
	ev.velocity = Vector3(0, 0, 12.0)
	ev.mass_kg = 2.0
	var p0 := []
	for f: Fighter in fs:
		p0.append(f.torso.global_position)
		c.hits.push_area(ev, f)
	var t0: Array = [0, 0, 0]
	var downs := [false, false, false]
	for i in 240:
		await get_tree().physics_frame
		for j in 3:
			if (fs[j] as Fighter).state == "down":
				downs[j] = true
	var out := []
	for j in 3:
		var f: Fighter = fs[j]
		var mv: Vector3 = f.torso.global_position - p0[j]
		var away: Vector3 = (specs[j][1] as Vector3)
		out.append([Vector2(mv.x, mv.z).length(), Vector2(mv.x, mv.z).normalized().dot(Vector2(away.x, away.z)), downs[j], int(_last(c, f).get("tier", -1))])
	print("   knockback Burst M at 0.5 / 1.5 / 3 m: %s" % [out])
	t.check(bool(out[0][2]) and int(out[0][3]) == Knockback.DOWN and float(out[0][0]) >= 1.0 and float(out[0][0]) <= 2.5, "at 0.5 m he is knocked down and thrown 1-2.5 m (%.2f)" % out[0][0])
	t.check(not bool(out[1][2]) and int(out[1][3]) == Knockback.STAGGER and float(out[1][0]) >= 0.3 and float(out[1][0]) <= 0.9, "at 1.5 m he staggers 0.3-0.9 m (%.2f)" % out[1][0])
	t.check(float(out[2][0]) < 0.02 and int(out[2][3]) == -1, "at 3 m (outside its radius) nothing (%.3f)" % out[2][0])
	for j in 2:
		t.check(float(out[j][1]) > 0.85, "thrown away from the centre (%d: %.2f)" % [j, out[j][1]])
	t.check(float(out[0][0]) > float(out[1][0]) and float(out[1][0]) > float(out[2][0]), "falling off with distance")
	_done(c)


# ------------------------------------------------------------------------------------------------ schools, Ward, turn

## Air and water push more than their damage: an air or a water bolt of the same momentum as a fire one pushes him further and
## hurts him less. The Ward lets half the push through.
func test_air_water_push_more_ward_halves() -> void:
	var c := _court()
	var dmg := {"v": 0.0}
	c.hits.landed.connect(func(_ev, _f, _part, res): dmg.v = float(dmg.v) + float(res.get("dmg", 0.0)))
	var out := {}
	for s in ["fire", "air", "water", "ward"]:
		var f := await _wiz(c, OPEN)
		if s == "ward":
			Knockback.ward_check = func(_f: Fighter, _dir: Vector3) -> bool: return true
		dmg.v = 0.0
		_bolt(c, f, f.torso, 31.0, "fire" if s == "ward" else s)
		var r := await _follow(f, 2.5)
		r.dmg = dmg.v
		r.rec = _last(c, f)
		out[s] = r
		Knockback.ward_check = Callable()
		await _gone(f)
	print("   knockback same J 31: fire %.2f m (%.1f hp) / air %.2f m (%.1f hp) / water %.2f m (%.1f hp) / warded fire %.2f m" % [out.fire.end, out.fire.dmg, out.air.end, out.air.dmg, out.water.end, out.water.dmg, out.ward.end])
	t.check(float(out.air.end) >= 1.5 * float(out.fire.end) and float(out.air.dmg) < float(out.fire.dmg), "air pushes further (%.2f vs %.2f) and hurts less (%.1f vs %.1f)" % [out.air.end, out.fire.end, out.air.dmg, out.fire.dmg])
	t.check(float(out.water.end) > float(out.fire.end) and float(out.water.dmg) < float(out.fire.dmg), "water pushes further (%.2f) and hurts less (%.1f)" % [out.water.end, out.water.dmg])
	t.check(is_equal_approx(float(out.ward.rec.dv), float(out.fire.rec.dv) * Tuning.f("defense.ward_push")), "the Ward lets half through (%s vs %s)" % [out.ward.rec.dv, out.fire.rec.dv])
	t.check(float(out.ward.end) < 0.6 * float(out.fire.end), "and he goes less far (%.2f vs %.2f)" % [out.ward.end, out.fire.end])
	_done(c)


## A hit high on the shoulder turns him; a hit on the middle of his chest does not.
func test_an_off_centre_hit_turns_him() -> void:
	var c := _court()
	var yaw := []
	for side in [false, true]:
		var f := await _wiz(c, OPEN)
		var part: VoxelPart = f.arm.R.upper if side else f.torso
		_bolt(c, f, part, 31.0, "fire")
		var r := await _follow(f, 1.5)
		yaw.append(r.yaw)
		if side:
			t.check(absf(float(_last(c, f).turn)) > 0.1, "the shoulder hit turns his trunk (%s rad)" % _last(c, f).turn)
		await _gone(f)
	print("   knockback turn: centre %.1f deg, right shoulder %.1f deg" % [yaw[0], yaw[1]])
	t.check(float(yaw[0]) < 8.0, "a centre hit hardly turns him (%.1f deg)" % yaw[0])
	t.check(float(yaw[1]) >= 15.0, "a shoulder hit turns him (%.1f deg)" % yaw[1])
	_done(c)


# ------------------------------------------------------------------------------------------------ flights

## Thrown into a wooden screen, he breaks it (everything breaks) and the landing is a blow on him; the caps hold: the
## greatest earth bolt sends him no faster than 8 m/s and no higher than 4.5 m/s up, and the courtyard's wall stops him.
func test_thrown_into_a_breakable_breaks_it_and_caps_hold() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var screen := c.add_wood_screen(OPEN + AHEAD * 2.2, 0.0)
	await _steps(4)
	_bolt(c, f, f.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire")
	var r := await _follow(f, 2.0)
	print("   knockback into the screen: broken %s, hits %s" % [screen.broken, c.knock.hits.map(func(h): return [h.what.get_class() if h.what != null else "floor", snappedf(float(h.J), 0.1)])])
	t.check(screen.broken, "the wood screen he was thrown into broke")
	t.check(c.knock.hits.any(func(h): return h.what == screen and float(h.J) >= 37.0), "struck by his body (0.12 x mass x speed)")
	await _gone(f)
	# The caps: a great charged earth bolt (386 N s) toward the wall 14 m away, and one from the middle of the yard at the
	# east wall 4 m away.
	for at in [OPEN, Vector3(6.0, 0.0, 0.0)]:
		var g := await _wiz(c, at, AHEAD if at == OPEN else Vector3(1, 0, 0))
		_bolt(c, g, g.torso, 1.4 * 3.2 * 30.0 * 2.875, "earth", AHEAD if at == OPEN else Vector3(1, 0, 0))
		var q := await _follow(g, 3.0)
		print("   knockback cap: from %s peak h %.2f m/s, up %.2f m/s, x %.2f..%.2f z %.2f..%.2f" % [at, q.vh, q.vy, q.min_x, q.max_x, q.min_z, q.max_z])
		t.check(float(_last(c, g).dv) <= Tuning.arr("knockback.dv_soft")[2] + 1e-6, "the push is capped (%s m/s)" % _last(c, g).dv)
		t.check(float(q.vy) <= Tuning.f("knockback.vy_max") + 0.6, "no higher than vy_max up (%.2f)" % q.vy)
		t.check(float(q.max_x) < 10.0 and float(q.min_x) > -10.0 and float(q.max_z) < 8.0 and float(q.min_z) > -8.0, "and never out of the courtyard")
		await _gone(g)
	_done(c)


## The dead are pushed as ragdolls (no fall, no rise); telekinesis grips (lifts him off his feet, holds him still) before
## it throws; no juggling (risen from a knockdown, a second great push only staggers him); a thrown wizard who lands on
## another knocks him over; the same push every run.
func test_dead_telekinesis_guard_and_the_same_every_run() -> void:
	var c := _court()
	# The dead.
	var d := await _wiz(c, OPEN)
	d.die("test")
	await _steps(120)
	var d0 := d.torso.global_position
	_bolt(c, d, d.torso, 31.0, "fire")
	await _steps(120)
	var dmv := d.torso.global_position - d0
	t.check(Vector2(dmv.x, dmv.z).length() > 0.1 and d.state == "dead" and not c.knock.flights.has(d.get_instance_id()), "a dead wizard is pushed as a ragdoll (%.2f m)" % Vector2(dmv.x, dmv.z).length())
	await _gone(d)
	# Telekinesis: the grip lifts him and holds him (his trunk rises, he hardly goes along) before the throw takes him.
	var k := await _wiz(c, OPEN)
	var k0 := k.torso.global_position
	_bolt(c, k, k.torso, 62.0, "telekinesis")
	var grip_s := Tuning.f("knockback.tk_grip_s")
	await _steps(int(grip_s * 120.0) - 2)
	var kg := k.torso.global_position - k0
	t.check(c.knock.gripped(k) and kg.y > 0.08 and Vector2(kg.x, kg.z).length() < 0.15, "telekinesis grips: lifted %.2f m, %.2f m along, held" % [kg.y, Vector2(kg.x, kg.z).length()])
	await _steps(120)
	var kt := k.torso.global_position - k0
	t.check(not c.knock.gripped(k) and kt.dot(AHEAD) > 0.8, "then throws him (%.2f m)" % kt.dot(AHEAD))
	t.check(c.knock.record.any(func(e): return is_same(e.f, k) and bool(e.tk) and e.has("grip")), "a grip on the record, then the throw")
	await _gone(k)
	# No juggling: knocked down, up again, and a second great push within 2 s only staggers him.
	var j := await _wiz(c, OPEN)
	_bolt(c, j, j.torso, 120.0, "water")
	var up_at := -1
	for i in 600:
		await get_tree().physics_frame
		if j.state == "stand" and i > 30:
			up_at = i
			break
	t.check(up_at > 0, "knocked down and up again (%.2f s)" % (float(up_at) / 120.0))
	await _steps(6)
	_bolt(c, j, j.torso, 120.0, "water")
	await _steps(3)
	t.eq(int(_last(c, j).tier), Knockback.STAGGER, "risen a moment ago, a great push only staggers him (no juggling)")
	await _gone(j)
	# The same push every run: two wizards in turn, the same bolt: the same push, the same tier, the same way.
	var recs := []
	var ends := []
	for i in 2:
		var w := await _wiz(c, OPEN)
		_bolt(c, w, w.torso, 62.0, "water")
		var r := await _follow(w, 2.0)
		var e := _last(c, w)
		recs.append([e.P, e.dv, e.tier, Vector3(snappedf(e.dir.x, 0.001), snappedf(e.dir.y, 0.001), snappedf(e.dir.z, 0.001))])
		ends.append(r.end)
		await _gone(w)
	t.eq(recs[0], recs[1], "the same push every run")
	t.check(absf(float(ends[0]) - float(ends[1])) < 0.05, "and the same travel (%.3f / %.3f)" % [ends[0], ends[1]])
	# A thrown wizard landing on another strikes him and knocks him over.
	var a := await _wiz(c, OPEN)
	var b_w := Wizard.spawn(c, OPEN + AHEAD * 1.6, OPEN, Color(0.2, 0.2, 0.4), 0, "ice", "Other", "adept")
	await _steps(60)
	_bolt(c, a, a.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire")
	var b_down := false
	for i in 240:
		await get_tree().physics_frame
		b_down = b_down or b_w.f.state == "down"
	t.check(c.knock.hits.any(func(h): return is_same(h.what, b_w.f)) and b_down, "a wizard thrown into another strikes him and knocks him over")
	_done(c)
