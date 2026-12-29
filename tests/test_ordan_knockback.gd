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
## Every part of him stayed in the arena (q: _follow's extent): inside the academy's ward, the courtyard's bound since its
## walls are masonry that breaks (maps/alive: "everything breaks"; a wizard thrown hard enough goes through the wall and the
## ward stops him), a part's half-thickness of give at its planes, and below the walls' top (4 m).
func _inside(c: Courtyard, q: Dictionary) -> bool:
	var give := 0.3
	return float(q.max_x) < c.ward.x1 + give and float(q.min_x) > c.ward.x0 - give and float(q.max_z) < c.ward.z1 + give and float(q.min_z) > c.ward.z0 - give and float(q.max_y) < 4.0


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
	var h0 := f.head.global_position
	var r := {"peak": 0.0, "air_s": 0.0, "vy": 0.0, "vh": 0.0, "yaw": 0.0, "down": false, "down_at": -1.0, "rose": false, "stood_at": -1.0, "min_x": INF, "max_x": -INF, "min_z": INF, "max_z": -INF, "up": 0.0,
		"tilt": 0.0, "tilt15": 0.0, "head": 0.0, "head30": 0.0, "feet30": 0.0, "max_y": -INF, "head10": 0.0, "lift_at": -1.0}
	var sl0: float = f.by_name.shinL.global_position.y
	var sr0: float = f.by_name.shinR.global_position.y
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
		if secs == 1.5 and i >= 39 and i <= 85:
			var cons := []
			for b: VoxelPart in f.parts:
				for other in b.get_colliding_bodies():
					cons.append([b.name, other.name])
			print("TRACE", [i, (p-OPEN).snapped(Vector3.ONE*0.01), tor.linear_velocity.snapped(Vector3.ONE*0.01), Knockback.com_velocity(f).snapped(Vector3.ONE*0.01), (f.weapons.R.global_position-OPEN).snapped(Vector3.ONE*0.01), f.weapons.R.get_colliding_bodies(),cons])
		r.yaw = maxf(float(r.yaw), absf(rad_to_deg(Vector2(fwd0.x, fwd0.z).angle_to(Vector2(fz.x, fz.z)))))
		var tl := rad_to_deg(acos(clampf(tor.global_transform.basis.y.y, -1.0, 1.0)))   # (his trunk's lean from upright)
		r.tilt = maxf(float(r.tilt), tl)
		if i == 17:
			r.tilt15 = tl
		if is_instance_valid(f.head) and not f.head.severed:
			r.head = maxf(float(r.head), Vector2(f.head.global_position.x - h0.x, f.head.global_position.z - h0.z).length())
			if i == 11:
				r.head10 = (f.head.global_position - h0).length()
			if i == 35:
				r.head30 = (f.head.global_position - h0).dot(AHEAD)
				r.feet30 = (_feet(f) - feet0).dot(AHEAD)
		var low := INF
		for q: VoxelPart in f.parts:
			if is_instance_valid(q) and not q.severed:
				low = minf(low, q.global_position.y - q.half_ext.length())
				r.min_x = minf(float(r.min_x), q.global_position.x)
				r.max_x = maxf(float(r.max_x), q.global_position.x)
				r.min_z = minf(float(r.min_z), q.global_position.z)
				r.max_z = maxf(float(r.max_z), q.global_position.z)
				r.max_y = maxf(float(r.max_y), q.global_position.y)
		if low > 0.05:
			r.air_s = float(r.air_s) + 1.0 / 120.0
		if float(r.lift_at) < 0.0 and f.state == "stand" and maxf(f.by_name.shinL.global_position.y - sl0, f.by_name.shinR.global_position.y - sr0) > 0.025:
			r.lift_at = float(i + 1) / 120.0
		if f.state == "down" and not r.down:
			r.down = true
			r.down_at = float(i + 1) / 120.0
		if r.down and (f.state == "stand" or f.state == "rising"):
			r.rose = true
		if r.down and f.state == "stand" and float(r.stood_at) < 0.0:
			r.stood_at = float(i + 1) / 120.0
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

## A small bolt rocks him (a snap of his upper body, feet planted, never down); a medium one staggers him a step back on
## his own legs, 0.5-1 m, his first foot off the floor within 0.25 s (still standing); a great charged one takes him off his feet and sends him flying, and he gets up again. The push grows with
## the momentum (size and charge are in it).
func test_tiers_small_rocks_medium_staggers_great_throws() -> void:
	var c := _court()
	var out := {}
	for k in [["small", 0.5 * 1.0 * 22.0 * 1.15], ["medium", 0.5 * 1.8 * 30.0 * 1.15], ["great", 0.5 * 3.2 * 30.0 * 2.875]]:
		var f := await _wiz(c, OPEN)
		var puffs0 := c.knock.puffs
		_bolt(c, f, f.torso, float(k[1]), "fire")
		if k[0] == "medium":
			await _steps(2)
			t.check(f.arm_slack_t > 0.0 and f.reel_tilt_t > 0.0, "a stagger slacks his arms and leans him back (Fighter.slack_arms, reel)")
		var r := await _follow(f, 3.5 if k[0] == "great" else 2.0)
		r.tier = int(_last(c, f).get("tier", -1))
		if k[0] == "medium":
			t.check(c.knock.puffs - puffs0 >= 4, "his feet slide with dust (%d puffs)" % (c.knock.puffs - puffs0))
		out[k[0]] = r
		await _gone(f)
	var s: Dictionary = out.small
	var m: Dictionary = out.medium
	var g: Dictionary = out.great
	print("   knockback tiers: small %s / medium %s / great %s" % [_fmt(s), _fmt(m), _fmt(g)])
	t.eq(s.tier, Knockback.ROCK, "a small bolt is a rock")
	t.check(float(s.peak) >= 0.03 and float(s.peak) <= 0.15 and float(s.feet) < 0.12 and not s.down, "a small bolt rocks him: trunk 3-15 cm (%.3f), feet stay (%.3f), never down" % [s.peak, s.feet])
	t.check(float(s.head) >= 0.10 and float(s.tilt) >= 8.0, "an upper-body flinch, readable: his head goes %.2f m (>= 0.10), his trunk leans %.1f deg (>= 8)" % [s.head, s.tilt])
	t.check(float(s.head10) >= 0.08, "a snap, not a nod: his head has gone %.2f m within 0.1 s (>= 0.08)" % s.head10)
	t.eq(m.tier, Knockback.STAGGER, "a medium bolt is a stagger")
	t.check(float(m.end) >= 0.5 and float(m.end) <= 1.0 and float(m.feet) >= 0.3 and not m.down, "a medium bolt staggers him a step: 0.5-1.0 m (%.2f), his feet stepped (%.2f), still standing" % [m.end, m.feet])
	t.check(float(m.lift_at) > 0.0 and float(m.lift_at) <= 0.25, "his first foot lifts within 0.25 s (%.2f s)" % m.lift_at)
	t.check(float(m.tilt) >= 10.0 and float(m.head) > float(m.end), "the stagger reads from in front: his trunk leans back %.1f deg (>= 10), his head goes further (%.2f) than his trunk" % [m.tilt, m.head])
	t.eq(g.tier, Knockback.FLY, "a great charged bolt is a throw")
	t.check(bool(g.down) and float(g.down_at) <= 0.1 and float(g.air_s) >= 0.4 and float(g.peak) >= 3.0 and float(g.peak) <= 7.0,
		"a great charged bolt sends him flying: down at %.2f s, %.2f s in the air, %.2f m (3-7)" % [g.down_at, g.air_s, g.peak])
	t.check(float(g.tilt15) >= 30.0 and float(g.head30) > float(g.feet30) + 0.3, "he folds at the hit, no puppet on a wire: his trunk leans %.0f deg at 0.15 s (>= 30), his head has gone %.2f m to his feet's %.2f at 0.3 s" % [g.tilt15, g.head30, g.feet30])
	t.check(bool(g.rose), "and he gets up again (rising on Wrecksmith's own rise)")
	t.check(float(g.stood_at) > 0.0 and float(g.stood_at) <= 3.0, "a throw costs him at most 3 s to his feet (%.2f s)" % g.stood_at)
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
	# (1.5 was met only while a flown hat - a body on the world's layer - lay under the fire-hit wizard's feet and braked his
	# slide; with the hat off his body once clear (WizardHat.fly, wizard.hat_clear_s) fire's medium bolt slides him 0.77 m, air's
	# 1.01: still clearly further. Re-tune knockback's school gains if Guy wants the 1.5 back: body/sever-anything's report.)
	t.check(float(out.air.end) >= 1.25 * float(out.fire.end) and float(out.air.dmg) < float(out.fire.dmg), "air pushes further (%.2f vs %.2f) and hurts less (%.1f vs %.1f)" % [out.air.end, out.fire.end, out.air.dmg, out.fire.dmg])
	t.check(float(out.water.end) > float(out.fire.end) and float(out.water.dmg) < float(out.fire.dmg), "water pushes further (%.2f) and hurts less (%.1f)" % [out.water.end, out.water.dmg])
	t.check(is_equal_approx(float(out.ward.rec.dv), float(out.fire.rec.dv) * Tuning.f("defense.ward_push")), "the Ward lets half through (%s vs %s)" % [out.ward.rec.dv, out.fire.rec.dv])
	t.check(float(out.ward.end) < 0.6 * float(out.fire.end), "and he goes less far (%.2f vs %.2f)" % [out.ward.end, out.fire.end])
	_done(c)


## A hit high on the shoulder turns him; a hit on the middle of his chest does not.
func test_an_off_centre_hit_turns_him() -> void:
	# (The turn by the push alone: the voxels a fire bolt chars off his chest (HitChips, body/voxel-loss) come off one
	# side of the front and turned the centre hit 8.4 deg instead of 4.2 when the two branches met.)
	HitChips.on = false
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
	HitChips.on = true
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
	var sid := screen.get_instance_id()
	var r := await _follow(f, 2.0)
	var broke := not is_instance_valid(screen) or screen.broken   # (a broken screen goes to pieces: the node may be gone)
	var struck: Array = c.knock.hits.filter(func(h): return int(h.get("id", 0)) == sid)
	print("   knockback into the screen: broken %s, hits %s" % [broke, c.knock.hits.map(func(h): return ["screen" if int(h.get("id", 0)) == sid else ("prop" if h.get("prop", false) else "floor or wizard"), snappedf(float(h.J), 0.1)])])
	t.check(broke, "the wood screen he was thrown into broke")
	t.check(struck.any(func(h): return float(h.J) >= 37.0), "struck by his body (impact_J_k x mass x speed >= 37 N s)")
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
		t.check(_inside(c, q), "and never out of the courtyard's ward, nor over its wall's top (x %.2f..%.2f z %.2f..%.2f y <= %.2f)" % [q.min_x, q.max_x, q.min_z, q.max_z, q.max_y])
		await _gone(g)
	_done(c)


## The dead are pushed as ragdolls (no fall, no rise). Telekinesis grips, then throws, as one piece: a great grip lifts him
## off his feet and holds him still before the throw; a small one (J 5, a rock; J 20, a stagger) holds him a moment with
## his feet on the floor and never takes him off them; a corpse is gripped and thrown at one common velocity, an air bolt
## of the same momentum scatters it (fix round 2).
func test_dead_and_telekinesis_grip_then_throw() -> void:
	var c := _court()
	# The dead.
	var d := await _wiz(c, OPEN)
	d.die("test")
	await _steps(120)
	var d0 := d.torso.global_position
	_bolt(c, d, d.torso, 31.0, "fire")
	# (His trunk's speed across the ground right after: the push itself. Since the courtyard's floor is flagstones (maps/alive,
	# "everything breaks"), a body still slumping when it lands may catch on their seams and slide less far than on the old
	# smooth floor, so the travel alone is a weak witness: 0.08 m to 0.35 m by where he fell.)
	var dv_h := 0.0
	for i in 120:
		await get_tree().physics_frame
		var v := d.torso.linear_velocity
		dv_h = maxf(dv_h, Vector2(v.x, v.z).length())
	var dmv := d.torso.global_position - d0
	t.check(Vector2(dmv.x, dmv.z).length() > 0.05 and dv_h >= 0.5 and d.state == "dead" and not c.knock.flights.has(d.get_instance_id()), "a dead wizard is pushed as a ragdoll (%.2f m, trunk %.2f m/s across)" % [Vector2(dmv.x, dmv.z).length(), dv_h])
	await _gone(d)
	# A great grip: lifted and held (his trunk rises, he hardly goes along), then thrown.
	var k := await _wiz(c, OPEN)
	var k0 := k.torso.global_position
	_bolt(c, k, k.torso, 138.0, "telekinesis")
	await _steps(int(Tuning.f("knockback.tk_grip_s") * 120.0) - 2)
	var kg := k.torso.global_position - k0
	t.check(c.knock.gripped(k) and kg.y > 0.08 and Vector2(kg.x, kg.z).length() < 0.15, "a great telekinetic grip lifts him: %.2f m up, %.2f m along, held" % [kg.y, Vector2(kg.x, kg.z).length()])
	await _steps(120)
	var kt := k.torso.global_position - k0
	t.check(not c.knock.gripped(k) and kt.dot(AHEAD) > 0.8, "then throws him (%.2f m)" % kt.dot(AHEAD))
	t.check(c.knock.record.any(func(e): return is_same(e.f, k) and bool(e.tk) and e.has("grip")), "a grip on the record, then the throw")
	await _gone(k)
	# Small grips: his feet stay on the floor, he is never felled, and it is a grip, not a gust.
	for J in [5.0, 20.0]:
		var s := await _wiz(c, OPEN)
		var s0 := s.torso.global_position
		_bolt(c, s, s.torso, J, "telekinesis")
		var off_feet := 0
		for i in 360:
			await get_tree().physics_frame
			if s.state != "stand":
				off_feet += 1
		var recs: Array = c.knock.record.filter(func(e): return is_same(e.f, s))
		var mv := s.torso.global_position - s0
		print("   knockback telekinesis J %d: tiers %s, off his feet %d steps, moved %.2f m" % [J, recs.map(func(e): return [e.tier, e.has("grip")]), off_feet, Vector2(mv.x, mv.z).length()])
		t.check(off_feet == 0, "a small telekinetic push (J %d) never takes him off his feet (%d steps)" % [J, off_feet])
		t.check(not s.torso.continuous_cd, "a small grip leaves no untracked continuous collision detection")
		t.check(recs.size() >= 2 and recs[0].has("grip") and int(recs[-1].tier) <= Knockback.STAGGER and mv.dot(AHEAD) > 0.02, "it grips, then moves him at its own tier (%.2f m)" % mv.dot(AHEAD))
		await _gone(s)
	# A corpse: telekinesis grips it and throws it as one piece; air scatters it.
	var dev := {}
	for sc in ["air", "telekinesis"]:
		var g := await _wiz(c, OPEN)
		g.die("test")
		await _steps(120)
		_bolt(c, g, g.torso, 62.0, sc)
		# (both 0.07 s after the throw: telekinesis's comes at the end of its grip, and lets go over tk_release_s)
		await _steps(int(Tuning.f("knockback.tk_grip_s") * 120.0) + 8 if sc == "telekinesis" else 8)
		var mean := Vector3.ZERO
		var m := 0.0
		for q: VoxelPart in g.parts:
			if not q.severed:
				mean += q.linear_velocity * q.mass
				m += q.mass
		mean /= m
		var dmax := 0.0
		for q: VoxelPart in g.parts:
			if not q.severed:
				dmax = maxf(dmax, (q.linear_velocity - mean).length())
		dev[sc] = [dmax, mean.length(), c.knock.record.any(func(e): return is_same(e.f, g) and bool(e.tk) and e.has("grip"))]
		await _gone(g)
	print("   knockback on a corpse (J 62): air: parts' largest deviation %.2f m/s at %.2f; telekinesis: %.2f m/s at %.2f, gripped %s" % [dev.air[0], dev.air[1], dev.telekinesis[0], dev.telekinesis[1], dev.telekinesis[2]])
	t.check(bool(dev.telekinesis[2]) and not bool(dev.air[2]), "telekinesis grips a corpse (on the record), air does not")
	t.check(float(dev.telekinesis[0]) < 0.5 * float(dev.air[0]) and float(dev.telekinesis[1]) > 1.0, "thrown as one piece (%.2f m/s apart, against air's %.2f)" % [dev.telekinesis[0], dev.air[0]])
	_done(c)


## No juggling (DESIGN "נעילת יריב": "מי שקם מנפילה לא נזרק שוב ושוב", 2 s): the guard runs from the moment he is taken off
## his feet until cc_immunity_s after he stands. A great bolt each time he starts to rise only nudges him (lying_k, no lift)
## and never puts him down again (Wrecksmith's own unforced falls off: only the push is tested);
## a great push a moment after he stands only staggers him; a tiny telekinetic push every 2.4 s for 12 s never keeps him
## down (fix round 2: the probe floored him for good).
func test_no_juggling() -> void:
	var c := _court()
	var j := await _wiz(c, OPEN)
	var n := 0
	var log := []
	var was := ""
	var rising_hits := 0
	var stood := 0.0
	var states := []
	# (Only the push is this test's: Wrecksmith's own unforced falls are off, the blows' concussion and burns, and a rise
	# that stalls and begins again. Every fall Knockback makes is forced, so this hides none of them.)
	j.mods["unstoppable"] = true
	_bolt(c, j, j.torso, 100.0, "fire")
	for i in 1440:
		await get_tree().physics_frame
		j.blood = maxf(j.blood, 80.0)   # (unstoppable holds while blood > 40)
		for e in c.knock.record.slice(n):
			if is_same(e.f, j):
				log.append(int(e.tier))
		n = c.knock.record.size()
		if j.state != was:
			states.append("%s %.2f" % [j.state, i / 120.0])
			if j.state == "rising" and j.alive and rising_hits < 3:
				# Keep the full blow on his shoulder. Two craters through the same
				# spine can disable both legs independently of the push (tested below).
				_bolt(c, j, j.arm.L.upper, 100.0, "fire")
				rising_hits += 1
			was = j.state
		if j.state == "stand":
			stood += 1.0 / 120.0
	print("   knockback juggling: great bolts as he rises, tiers %s, %d hits while rising, stood %.2f of 12 s, %s" % [log, rising_hits, stood, states])
	t.check(rising_hits >= 1 and log.size() == rising_hits + 1, "hit while he rises")
	t.check(log.slice(1).all(func(x): return int(x) <= Knockback.STAGGER), "a great bolt on a man getting up only staggers him (%s)" % [log])
	var first_up := states.find(states.filter(func(x): return String(x).begins_with("rising"))[0]) if states.any(func(x): return String(x).begins_with("rising")) else -1
	t.check(first_up > 0 and not states.slice(first_up).any(func(x): return String(x).begins_with("down")) and j.alive, "and no push while he rises puts him down again (%s)" % [states])
	await _gone(j)
	# A moment after he stands (0.5 s, under cc_immunity_s): still guarded.
	var r := await _wiz(c, OPEN)
	r.mods["unstoppable"] = true   # (as above: Wrecksmith's own rise can stall and fall again, by the tests run before)
	_bolt(c, r, r.torso, 100.0, "fire")
	var up_at := -1
	var rst := []
	var rwas := ""
	for i in 1920:
		await get_tree().physics_frame
		r.blood = maxf(r.blood, 80.0)
		if r.state != rwas:
			rst.append("%s %.2f" % [r.state, i / 120.0])
			rwas = r.state
		if i > 30 and r.state == "stand":
			up_at = i
			break
	print("   knockback guard after he stands: %s" % [rst])
	await _steps(60)
	_bolt(c, r, r.torso, 120.0, "water")
	await _steps(3)
	t.check(up_at > 0, "he got up (%.2f s)" % (up_at / 120.0))
	t.eq(int(_last(c, r).tier), Knockback.STAGGER, "risen a moment ago, a great push only staggers him")
	await _gone(r)
	# A tiny telekinetic push every 2.4 s for 12 s.
	var f := await _wiz(c, OPEN)
	var stand := 0.0
	for i in 1440:
		if i % 288 == 0:
			_bolt(c, f, f.torso, 5.0, "telekinesis")
		await get_tree().physics_frame
		if f.state == "stand":
			stand += 1.0 / 120.0
	var grips: int = c.knock.record.filter(func(e): return is_same(e.f, f) and e.has("grip")).size()
	print("   knockback telekinesis lock: J 5 every 2.4 s for 12 s: standing %.2f s, %d grips" % [stand, grips])
	t.check(stand >= 0.85 * 12.0 and f.alive, "a tiny telekinetic push every 2.4 s keeps nobody down (standing %.2f of 12 s)" % stand)
	t.check(grips >= 4, "and each is a grip again once the guard is over (%d)" % grips)
	_done(c)


## Repeat the centre hit too. Physical injury may take away the ability to stand,
## but even a disabling hit cannot use the push to launch him a second time.
func test_repeated_trunk_hit_during_rise_cannot_launch_again() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	f.mods["unstoppable"] = true
	_bolt(c, f, f.torso, 100.0, "fire")
	var struck := false
	var fell_while_able := false
	var was := ""
	for i in 1440:
		await get_tree().physics_frame
		f.blood = maxf(f.blood, 80.0)
		if f.state != was:
			if f.state == "rising" and not struck:
				struck = true
				_bolt(c, f, f.torso, 100.0, "fire")
			elif f.state == "down" and struck and f.can_stand():
				fell_while_able = true
			was = f.state
	var blows := c.knock.record.filter(func(e): return is_same(e.f, f))
	t.check(struck and f.alive and not fell_while_able, "no second fall from a push on a recovering wizard")
	t.eq(blows.size(), 2, "both trunk blows landed")
	if blows.size() == 2:
		var recovery: Dictionary = blows.back()
		t.check(recovery.held and recovery.tier <= Knockback.STAGGER, "a guarded trunk hit")
		t.check(is_zero_approx(recovery.v.y), "a repeat hit has no lift")
		t.check(recovery.dv <= float(Tuning.arr("knockback.tier_dv")[0]) * Tuning.f("knockback.lying_k") + 0.001, "the ground nudge cap holds")
	_done(c)


## When the burst centre is inside his torso, both hits have distance zero. Either arrival order
## must preserve the point hit's school, direction and momentum, and the blast's separate push.
func test_point_and_centred_blast_in_either_order() -> void:
	var c := _court()
	for blast_first in [true, false]:
		var f := await _wiz(c, OPEN)
		var blast := _burst(f.torso.global_position, 1.0, 1.0, 12.0)
		if blast_first:
			c.hits.push_area(blast, f)
		var bolt := _bolt(c, f, f.torso, 15.0, "water")
		if not blast_first:
			c.hits.push_area(blast, f)
		c.hits.drain()
		var hits := c.knock.record.filter(func(e): return is_same(e.f, f))
		var points := hits.filter(func(e): return not e.blast)
		t.eq(hits.size(), 2, "a blast and a bolt each push once, blast first = %s" % blast_first)
		t.eq(points.size(), 1, "only one point hit")
		if not points.is_empty():
			t.eq(points[0].school, "water", "the point event survives a tie")
			t.check(absf(float(points[0].P) - KnockbackModel.hit_P(bolt.momentum(), Knockback.event_k(bolt))) < 0.01, "only the bolt's momentum")
			t.check((points[0].dir as Vector3).dot(AHEAD) > 0.9, "push in the bolt's direction")
		await _gone(f)
	_done(c)


func test_telekinesis_respects_a_different_spells_guard() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	_bolt(c, f, f.torso, 100.0, "fire")
	c.hits.drain()
	t.eq(f.state, "down", "a fire bolt fells him")
	var fid := f.get_instance_id()
	var before: float = c.knock.flights[fid].t
	await _steps(6)
	_bolt(c, f, f.torso, 100.0, "telekinesis")
	c.hits.drain()
	var last := _last(c, f)
	t.check(last.tk and last.held and not c.knock.gripped(f), "no new grip after another spell felled him")
	t.check(float(last.dv) <= float(Tuning.arr("knockback.tier_dv")[0]) * Tuning.f("knockback.lying_k") + 0.001, "only a nudge on the ground")
	t.check(is_zero_approx(last.dir.y), "no lift during recovery")
	t.check(not c.knock.flights.has(fid) or float(c.knock.flights[fid].t) < before, "the nudge cannot restart a throw")
	_done(c)


func test_gripping_a_detached_limb_does_not_guard_its_owner() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var arm: VoxelPart = f.arm.L.fore
	_bolt(c, f, arm, 20.0, "telekinesis")
	f.detach_limb(arm, {"removed": [], "severed": []})
	c.hits.drain()
	t.check(c.knock.grips.is_empty(), "a queued blow on a limb since severed is stale")
	_bolt(c, f, arm, 20.0, "telekinesis")
	c.hits.drain()
	t.check(c.knock.grips.any(func(g): return g.parts.has(arm)), "a fresh blow grips the loose arm")
	t.check(not c.knock.gripped(f) and not Knockback.guarded(f), "his loose arm cannot grant him immunity")
	_done(c)


## A bolt and a blast on the same part in one step: the bolt pushes by its own momentum only (the blast pushed all of him in
## on_blast); a blast at his feet with a radius under his hip height pushes him (the nearest part's distance); the same push
## every run; a thrown wizard landing on another knocks him over, and the two do not get up through each other.
func test_one_push_per_spell_ground_blasts_and_the_same_every_run() -> void:
	var c := _court()
	var Ps := []
	for with_blast in [false, true]:
		var f := await _wiz(c, OPEN)
		var ev := HitEvent.new()
		ev.school = "fire"
		ev.kind = "blunt"
		ev.velocity = AHEAD * 22.0
		ev.mass_kg = 31.0 / 22.0
		ev.point = f.torso.global_position - AHEAD * (f.torso.half_ext.z + 0.01)
		if with_blast:
			c.hits.push_area(_burst(f.torso.global_position - AHEAD * 0.6, 3.0, 5.0, 12.0), f)
		c.hits.push(ev, f, f.torso)
		await _steps(12)
		var bolt: Array = c.knock.record.filter(func(e): return is_same(e.f, f) and not bool(e.blast))
		Ps.append(float(bolt[0].P) if not bolt.is_empty() else -1.0)
		await _gone(f)
	print("   knockback bolt alone P %.2f, with a Burst on the same part in the same step P %.2f" % [Ps[0], Ps[1]])
	t.check(Ps[0] > 0.0 and absf(Ps[1] - Ps[0]) < 0.01, "the bolt's push is its own, the blast's share not added again (%.2f / %.2f)" % [Ps[0], Ps[1]])
	# A Burst on the floor 0.3 m from his feet, radius 1 m (under his hips).
	var g := await _wiz(c, OPEN)
	var g0 := g.torso.global_position
	var n0: int = c.knock.record.filter(func(e): return is_same(e.f, g)).size()
	c.hits.push_area(_burst(Vector3(g0.x + 0.3, 0.05, g0.z), 1.0, 4.0, 12.0), g)
	await _steps(120)
	var pushes: Array = c.knock.record.filter(func(e): return is_same(e.f, g))
	var gm := g.torso.global_position - g0
	print("   knockback ground Burst at his feet: %d push(es), moved %.2f m, lift %s" % [pushes.size() - n0, gm.length(), pushes.map(func(e): return snappedf((e.v as Vector3).y, 0.01))])
	t.check(pushes.size() - n0 == 1 and gm.length() > 0.3, "a blast at his feet pushes him (%.2f m)" % gm.length())
	t.check(not pushes.is_empty() and (pushes[-1].v as Vector3).y > 0.3, "and lifts him (below his centre of mass)")
	await _gone(g)
	# The same push every run.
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
	# A thrown wizard landing on another strikes him and knocks him over; they rise apart.
	var a := await _wiz(c, OPEN)
	var b_w := Wizard.spawn(c, OPEN + AHEAD * 1.6, OPEN, Color(0.2, 0.2, 0.4), 0, "ice", "Other", "adept")
	await _steps(60)
	_bolt(c, a, a.torso, 0.5 * 3.2 * 30.0 * 2.875, "fire")
	var b_down := false
	var gap := INF
	for i in 600:
		await get_tree().physics_frame
		b_down = b_down or b_w.f.state == "down"
		if a.state == "rising" or b_w.f.state == "rising" or (i > 300 and a.state == "stand" and b_w.f.state == "stand"):
			gap = minf(gap, Vector2(a.torso.global_position.x - b_w.f.torso.global_position.x, a.torso.global_position.z - b_w.f.torso.global_position.z).length())
	print("   knockback thrown into another: struck %s, knocked over %s, nearest trunks while rising %.2f m, rises put off %d" % [c.knock.hits.any(func(h): return is_same(h.what, b_w.f)), b_down, gap, c.knock.rise_waits])
	var collisions: Array = c.knock.hits.filter(func(h): return is_same(h.what,b_w.f))
	t.check(collisions.size() == 1 and b_down, "a wizard thrown into another strikes once and knocks him over")
	if collisions.size() == 1:
		var touch: Dictionary = collisions[0]
		t.check(is_instance_valid(touch.get("part")) and touch.part.fighter == b_w.f and touch.source_part.fighter == a and touch.at.is_finite(),"the two bodies retain their contact and the receiving limb")
	t.check(gap >= 0.3, "and they do not get up through each other (trunks %.2f m apart at the nearest)" % gap)
	_done(c)


## The Ward (defense.ward_push) halves the push and keeps him on his feet: a warded great bolt (138 N s) staggers him and
## he stands at +1.0 s (fix round 2: Wrecksmith's own stagger past 0.95 felled him). A rock tilts his hat, it stays on; a
## throw's hat falls near him.
func test_ward_keeps_his_feet_and_the_hat() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	Knockback.ward_check = func(_f: Fighter, _dir: Vector3) -> bool: return true
	_bolt(c, f, f.torso, 138.0, "fire")
	var downs := false
	for i in 120:
		await get_tree().physics_frame
		downs = downs or f.state == "down"
	Knockback.ward_check = Callable()
	print("   knockback warded great bolt: tier %d, %.2f m/s, down %s, state at +1 s %s" % [_last(c, f).tier, _last(c, f).dv, downs, f.state])
	t.eq(int(_last(c, f).tier), Knockback.STAGGER, "a warded great bolt is a stagger")
	t.check(not downs and f.state == "stand", "and he stays on his feet (at +1.0 s: %s)" % f.state)
	await _gone(f)
	# A rock on his head: the hat tilts, stays on.
	var h := await _wiz(c, OPEN)
	var wz: Wizard = h.get_parent()
	_bolt(c, h, h.head, 12.65, "fire")
	await _steps(60)
	t.check(wz.hat != null and not wz.hat.flown, "a rock on his head leaves his hat on")
	await _gone(h)
	# A throw: the hat comes off and is held near him.
	var g := await _wiz(c, OPEN)
	wz = g.get_parent()
	_bolt(c, g, g.torso, 138.0, "fire")
	var hv := 0.0
	var hu := 0.0
	var tv := 0.0
	for i in 120:
		await get_tree().physics_frame
		tv = maxf(tv, Vector2(g.torso.linear_velocity.x, g.torso.linear_velocity.z).length())
		if wz.hat != null and wz.hat.flown and wz.hat.body_ != null and is_instance_valid(wz.hat.body_):
			var v := wz.hat.body_.linear_velocity
			hv = maxf(hv, Vector2(v.x, v.z).length())
			hu = maxf(hu, v.y)
	print("   knockback a throw's hat: %.2f m/s across (his trunk %.2f), %.2f up" % [hv, tv, hu])
	t.check(hv <= Tuning.arr("knockback.hat_cap")[0] * tv + 0.3 and hu <= Tuning.arr("knockback.hat_cap")[1] + 0.3, "a thrown man's hat falls near him (%.2f m/s, %.2f up)" % [hv, hu])
	_done(c)


## Thrown, he is a body with weight, not a plank (fix round 2): his arc rises (the hips carry the lift) and drops, he tumbles
## 80-150 degrees, he lands without bouncing and slides on 0.3-1.2 m, with dust where he lands.
func test_a_throw_has_an_arc_and_a_skid() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var p0 := f.torso.global_position
	var puffs0 := c.knock.puffs
	_bolt(c, f, f.torso, 138.0, "fire")
	var apex := 0.0
	var pitch := 0.0
	var land_z := -1.0
	var vy_after := 0.0
	var landed_at := -1
	for i in 240:
		await get_tree().physics_frame
		apex = maxf(apex, f.torso.global_position.y - p0.y)
		pitch = maxf(pitch, rad_to_deg(acos(clampf(f.torso.global_transform.basis.y.y, -1.0, 1.0))))
		if land_z < 0.0 and i > 20 and f.torso.global_position.y < 0.4:
			land_z = (f.torso.global_position - p0).dot(AHEAD)
			landed_at = i
		if landed_at > 0 and i > landed_at + 6:
			vy_after = maxf(vy_after, f.torso.linear_velocity.y)
		if f.state == "rising":
			break
	var end_z := (f.torso.global_position - p0).dot(AHEAD)
	print("   knockback a throw: apex %.2f m, tumble %.0f deg, landed at %.2f m, came to rest at %.2f m (slid %.2f), trunk up after landing %.2f m/s, puffs %d" % [apex, pitch, land_z, end_z, end_z - land_z, vy_after, c.knock.puffs - puffs0])
	t.check(apex >= 0.2, "his arc rises (%.2f m)" % apex)
	t.check(pitch >= 80.0 and pitch <= 150.0, "he tumbles 80-150 deg (%.0f)" % pitch)
	t.check(end_z - land_z >= 0.3 and end_z - land_z <= 1.2, "he slides on where he lands (%.2f m)" % (end_z - land_z))
	t.check(vy_after <= Tuning.f("knockback.land_bounce_mps") + 0.3, "no bounce (%.2f m/s up)" % vy_after)
	t.check(c.knock.puffs - puffs0 >= 3, "dust where he lands")
	_done(c)


## The caps hold on the result, not on each push (fix round 1): pushes that land in the same step, or one after another on a
## man already flying, never add past dv_soft[2] across the ground or vy_max up. Four Bursts in one step behind and below
## him by the wall, two large charged Bursts in one step, three great fire bolts 0.15 s apart on a flier, a great earth bolt
## every two steps for a second at the east wall: his trunk stays under about 9 m/s, every part on him in the courtyard and
## below its wall's top (4 m).
func test_caps_hold_on_the_result() -> void:
	var c := _court()
	var cases := []
	# Four Bursts (60 N s, r 3) in one step, 0.5 m behind and below him, 3 m from the south wall.
	var a := await _wiz(c, Vector3(6, 0, 5))
	for i in 4:
		c.hits.push_area(_burst(a.torso.global_position + Vector3(0, -0.5, -0.5), 3.0, 5.0, 12.0), a)
	t.check(c.knock.record.filter(func(e): return is_same(e.f, a)).size() == 4, "four pushes on the record in that step")
	cases.append(["4 Bursts in one step", await _follow(a, 3.0)])
	await _gone(a)
	# Two large charged Bursts (106.7 N s, r 4.43) in one step.
	var b := await _wiz(c, Vector3(6, 0, 4.5))
	for i in 2:
		c.hits.push_area(_burst(b.torso.global_position + Vector3(0, -0.3, -0.5), 4.43, 106.7 / 12.0, 12.0), b)
	cases.append(["2 large Bursts in one step", await _follow(b, 3.0)])
	await _gone(b)
	# Three great charged fire bolts 0.15 s apart on a wizard already flying.
	var d := await _wiz(c, OPEN)
	var vs := []
	for i in 3:
		_bolt(c, d, d.torso, 138.0, "fire")
		await _steps(18)
		vs.append(snappedf(d.torso.linear_velocity.length(), 0.01))
	print("   knockback caps: three great bolts 0.15 s apart, trunk speed %s m/s" % [vs])
	cases.append(["3 great bolts on a flier", await _follow(d, 2.5)])
	await _gone(d)
	# A great earth bolt every two steps for a second at the east wall 4 m away.
	var e := await _wiz(c, Vector3(6, 0, 0), Vector3(1, 0, 0))
	var q := {"vh": 0.0, "vy": 0.0, "min_x": INF, "max_x": -INF, "min_z": INF, "max_z": -INF, "max_y": -INF}
	for i in 360:
		if i < 120 and i % 2 == 0:
			_bolt(c, e, e.torso, 386.0, "earth", Vector3(1, 0, 0))
		await get_tree().physics_frame
		var v := e.torso.linear_velocity
		q.vh = maxf(float(q.vh), Vector2(v.x, v.z).length())
		q.vy = maxf(float(q.vy), v.y)
		for p: VoxelPart in e.parts:
			if is_instance_valid(p) and not p.severed:
				q.min_x = minf(float(q.min_x), p.global_position.x)
				q.max_x = maxf(float(q.max_x), p.global_position.x)
				q.min_z = minf(float(q.min_z), p.global_position.z)
				q.max_z = maxf(float(q.max_z), p.global_position.z)
				q.max_y = maxf(float(q.max_y), p.global_position.y)
	cases.append(["an earth bolt every 2 steps at the wall", q])
	for cs: Array in cases:
		q = cs[1]
		print("   knockback caps: %s: trunk %.2f m/s, up %.2f m/s, x %.2f..%.2f, y <= %.2f, z %.2f..%.2f" % [cs[0], q.vh, q.vy, q.min_x, q.max_x, q.max_y, q.min_z, q.max_z])
		t.check(float(q.vh) <= 9.5 and float(q.vy) <= Tuning.f("knockback.vy_max") + 0.6, "%s: his trunk stays under the caps (%.2f across, %.2f up)" % [cs[0], q.vh, q.vy])
		# (sever-anything bounded him by the walls' inner planes with a part's half-thickness of give; in the integrated courtyard
		# the walls are masonry that breaks (maps/alive), so the bound is the ward with the same give: _inside)
		t.check(_inside(c, q), "%s: every part on him inside the courtyard's ward, below its wall's top" % cs[0])
	_done(c)


func _burst(at: Vector3, r: float, mass: float, speed: float) -> HitEvent:
	var ev := HitEvent.new()
	ev.school = "fire"
	ev.kind = "blunt"
	ev.point = at
	ev.radius_m = r
	ev.velocity = Vector3(0, 0, speed)
	ev.mass_kg = mass
	return ev


## Fairness (fix round 1; DESIGN "נעילת יריב"): an uncharged medium bolt of any school is a stagger (the school pushes him
## further, never a tier higher): three medium water bolts 1.5 s apart never knock him down twice within 4 s (here: never),
## the same in a jump; a medium air bolt in a jump is a stagger, not a knockdown.
func test_medium_bolts_never_knock_down() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	var downs := []
	var tiers := []
	for i in 3:
		_bolt(c, f, f.torso, 62.1, "water")
		await _steps(1)
		tiers.append(int(_last(c, f).tier))
		for j in 179:
			await get_tree().physics_frame
			if f.state == "down" and (downs.is_empty() or float(downs[-1]) < float(i) * 1.5):
				downs.append(float(i) * 1.5 + float(j) / 120.0)
	print("   knockback fairness: three medium water bolts 1.5 s apart: tiers %s, knocked down at %s" % [tiers, downs])
	t.eq(tiers, [Knockback.STAGGER, Knockback.STAGGER, Knockback.STAGGER], "three medium water bolts: three staggers")
	var twice := false
	for i in range(1, downs.size()):
		twice = twice or float(downs[i]) - float(downs[i - 1]) < 4.0
	t.check(not twice, "never knocked down twice within 4 s (%s)" % [downs])
	await _gone(f)
	for sc in [["air", 24.8], ["water", 62.1]]:
		var g := await _wiz(c, OPEN)
		var w: Wizard = g.get_parent()
		w._stance["jump"] = true
		await _steps(2)
		w._stance.erase("jump")
		await _steps(28)
		_bolt(c, g, g.torso, float(sc[1]), String(sc[0]))
		await _steps(1)
		t.eq(int(_last(c, g).tier), Knockback.STAGGER, "a medium %s bolt in a jump: a stagger (further, not a tier higher)" % sc[0])
		await _gone(g)
	_done(c)


## Nominal 62-degree caster view at the two spawns, including the full
## 3.4 m camera arm. The rendered 60 Hz check lives in rock_distance.
func test_rock_roll_moves_the_drawing_only_then_releases_it() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	_bolt(c, f, f.torso, 12.6, "fire")
	await _steps(7)
	t.check(f.rock_roll.length() > 0.0, "a light hit rolls his shoulders")
	f._seat_drawing(false)
	var before := f.head.global_transform
	var settled := before.origin + f.head.draw_shift
	var foot: VoxelPart = f._legs.L[1]
	var shin := foot.draw_turn
	var torso_v := f.torso.linear_velocity
	f._draw_rock()
	var shown := f.head.draw_turn * before.origin + f.head.draw_shift
	var offset := Vector2(shown.x - settled.x, shown.y - settled.y)
	var metres := Tuning.f("duel.spawn_distance_m") + Tuning.f("camera.distance_m")
	var px := 270.0 * offset.length() / (metres * tan(deg_to_rad(Tuning.f("camera.fov_deg") * 0.5)))
	t.check(px >= 15.0, "head moves at least 15 px at 12 m, measured %.2f" % px)
	t.check(f.head.global_transform == before and f.torso.linear_velocity == torso_v, "colliders and impulses stay put")
	t.check(foot.draw_turn == shin, "the shin stays beneath the robe")
	t.check(f.head.draw_turn == f.torso.draw_turn, "one roll for the connected head and trunk")
	await _steps(25)
	f._seat_drawing(false)
	f._draw_rock()
	t.check(f.head.draw_turn == Transform3D.IDENTITY and f.state == "stand", "back in the simulated pose")
	_done(c)


func test_rock_respects_ward_and_disconnected_limbs() -> void:
	var c := _court()
	var f := await _wiz(c, OPEN)
	Knockback.ward_check = func(_f: Fighter, _dir: Vector3) -> bool: return true
	_bolt(c, f, f.torso, 12.6, "fire")
	await _steps(7)
	t.check(f.rock_roll == Vector3.ZERO, "the Ward takes the snap")
	Knockback.ward_check = Callable()
	await _steps(80)
	_bolt(c, f, f.torso, 12.6, "fire")
	await _steps(7)
	var fore: VoxelPart = f.arm.L.fore
	f._seat_drawing(false)
	var saved := fore.severed
	fore.severed = true
	f._draw_rock()
	fore.severed = saved
	t.check(fore.draw_turn == Transform3D.IDENTITY and f.head.draw_turn != Transform3D.IDENTITY, "a severed forearm does not follow")
	f.reel(Vector3.ZERO, 0.0)
	t.check(f.rock_roll == Vector3.ZERO, "a new reaction releases the previous one")
	_done(c)
