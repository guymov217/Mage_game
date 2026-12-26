extends "res://scripts/duel/pairs/pair_forms.gd"
## Fire then Air: BLASTFIRE. A small hard ball that sits down on what it meets and breathes in: for a moment the air, the dust and
## whoever is near are drawn to it. Then it goes off. A ring of dust runs out over the floor, everything loose is thrown away from the
## middle, a man is thrown off his feet, and a mushroom of fire and black smoke stands where it was. It passes over whoever lies down.
const HOT := [Color("fff0b8"), Color("ffc24a"), Color("ff8a1e"), Color("ea4a10"), Color("8f2409")]
const SOOT := [Color("2a2321"), Color("3a302c"), Color("1c1716"), Color("4a3d37")]
const DUST := [Color("b9a78f"), Color("9d8b75"), Color("d2c3ad")]
var charges: Array = []              # {at, t, wait, r, k, on: Fighter, off: Vector3, kind}
var clouds: Array = []               # {at, r, t, n}
var _tick := 0.0
var _outward := {}                   # one brief outward gust per body, even in a chain


func release_look() -> Dictionary:
	return {"chunks": [HOT[1], HOT[2], SOOT[1]], "sparks": [HOT[0], HOT[1]], "light": HOT[1], "n": 14}


func busy() -> bool:
	return age < 0.4 or not charges.is_empty() or not clouds.is_empty()


func glows() -> Array:
	var out := []
	for c: Dictionary in clouds.slice(-2):
		if float(c.t) < 0.9:
			out.append({"at": (c.at as Vector3) + UP * 0.8, "c": HOT[1], "e": 3.4 * (1.0 - float(c.t) / 0.9), "r": 3.0 * float(c.r)})
	for c: Dictionary in charges.slice(0, 2):
		out.append({"at": _where(c), "c": HOT[2], "e": 1.6, "r": 2.2})
	return out


# ------------------------------------------------------------------------------------------------ forms

func _place_charge(at: Vector3, r: float, k: float, wait: float, on: Fighter = null) -> Dictionary:
	var c := {"at": at, "t": 0.0, "wait": wait, "r": r, "k": k, "on": on, "off": Vector3.ZERO, "n": charges.size() + clouds.size()}
	if on != null:
		c.off = at - on.torso.global_position
	charges.append(c)
	return c


func bolt() -> void:
	throw_body("fire", budget * float(cfg.ball_k), _sits, _ball)
	cue("coal_out", ev.tip)


func burst() -> void:
	var at := source.torso.global_position + flat_aim() * float(cfg.burst_m)
	_place_charge(at, spec.radius_m * float(cfg.burst_r_k), 1.0, float(cfg.draw_s) * 0.6)
	cue("fire_in", at)


func beam() -> void:
	super()
	cue("coal_out", ev.tip)


## Five balls at the height of a man's chest, each on its own breath. Whatever comes through sets one off, and it sets off the next.
func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		_place_charge(foot + UP * float(cfg.hang_m), float(cfg.wall_r_m), 0.75, INF)
	cue("coal_out", spot_ahead())


func nova() -> void:
	var c := source.torso.global_position
	var n := int(cfg.nova_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * i / n)
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(c, c + d * spec.radius_m * 0.6, MASK))
		var at: Vector3 = hit.position - d * 0.2 if not hit.is_empty() else c + d * spec.radius_m * 0.6
		_place_charge(at - UP * 0.4, spec.radius_m * float(cfg.nova_r_k), 0.9, float(cfg.draw_s) * 0.8)
	cue("fire_in", c)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("brand_rack", spot)


## The great one: it breathes in for more than a second, and everything within reach is pulled toward it; then it goes.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		var c := _place_charge(spot + UP * 1.0, float(cfg.great_r_m), 1.0, float(cfg.great_s))
		c["great"] = true
		cue("fire_in", spot)


func imbue() -> void:
	set_coat(func(_h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("burst_coat")
		_place_charge(part.global_position, float(cfg.wall_r_m) * 1.1, 0.9, 0.1))
	cue("coal_out", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ in, and out

func _sits(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	var at: Vector3 = (hit.at as Vector3) + (hit.get("normal", UP) as Vector3) * 0.12
	if p.ward_hit:
		note("ward")
		if f != null:
			blocked[f.get_instance_id()] = true
		f = null
	_place_charge(at, by_size("blast_m"), 1.0, float(cfg.draw_s), f)
	note("sits", at)
	cue("fire_in", at)


func _where(c: Dictionary) -> Vector3:
	return (c.on as Fighter).torso.global_position + (c.off as Vector3) if c.on != null and is_instance_valid(c.on) and is_instance_valid(c.on.torso) else c.at


func work(dt: float) -> void:
	_ride_out(dt)
	var jet := stream(dt)
	_tick -= dt
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_place_charge((jet.to as Vector3) - (jet.dir as Vector3) * 0.15, float(cfg.beam_r_m), float(cfg.beam_k), 0.12)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_place_charge(at + UP * 0.15, by_size("blast_m"), 1.0, 0.12)
		cue("fire_in", at)
	for c: Dictionary in charges.duplicate():
		c.t = float(c.t) + dt
		var at := _where(c)
		if is_inf(float(c.wait)):
			if retired or age > spec.duration_s:
				charges.erase(c)
				splash(at, UP, 6, 1.6, 0.1, SOOT)
			elif age > float(cfg.arm_s) and _crossed(at):
				c.wait = float(c.t) + 0.05
			continue
		_draw_in(c, at, dt)
		if float(c.t) >= float(c.wait):
			charges.erase(c)
			_boom(at, float(c.r), float(c.k), c.has("great"))
	for c: Dictionary in clouds:
		c.t = float(c.t) + dt
	clouds = clouds.filter(func(c): return float(c.t) < float(cfg.cloud_s))


func _crossed(at: Vector3) -> bool:
	for f: Fighter in others():
		if flat_gap(f, at) < float(cfg.trip_m) and not DuelDodge.passing(f):
			return true
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.distance_to(at) < float(cfg.trip_m) * 0.8:
			note("shot_down", at)
			p.vel *= -0.3
			return true
	return false


## The breath before: he is pulled a step toward it, and so is all that lies loose.
func _draw_in(c: Dictionary, at: Vector3, dt: float) -> void:
	var great: bool = c.has("great")
	for f: Fighter in others():
		var skin := skin_at(f, at)
		var d := (at - skin).slide(UP)
		if d.length() < float(c.r) * (1.4 if great else 1.15) and d.length() > 0.55 and not f.in_air() and not DuelDodge.passing(f) and sees(at, skin):
			# Ease out of the pull before detonation. Carrying the full inward
			# speed into the blast cancels its outward kick, especially on a Bolt.
			var remaining := maxf(0.0, float(c.wait) - float(c.t))
			var speed := float(cfg.in_mps) * clampf(remaining / float(cfg.draw_s), 0.0, 1.0)
			carry(f, d.normalized() * speed, float(cfg.in_mps2) * (1.0 if not great else 0.55), dt)
			note("drawn", f)


func _boom(at: Vector3, r: float, k: float, great := false) -> void:
	note("boom", at)
	cue("blast_out", at)
	clouds.append({"at": at, "r": r, "t": 0.0, "n": clouds.size() + cast_id, "great": great})
	splash(at, UP, 30, 7.0 * sqrt(r / 2.0), 0.15, HOT, 1.6)
	splash(at, UP, 16, 5.5, 0.17, SOOT)
	var foot := ground(at)
	if foot.is_finite():
		home.scar.mark(foot, minf(1.5, r * 0.55), "char")
	home.scar.smoke(at, r * 0.4, 2.4)
	for i in 4:
		home.touch("fire", "burn", at + Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * r * 0.4, 12.0, at, self)
	home.touch("air", "blast", at, 20.0, at, self)
	for q: Array in near(at, r):
		_throw(q[0], q[2], at, k * (1.0 - 0.55 * float(q[1]) / r))
	if source.alive and spec.form not in ["nova", "imbue", "burst"] and source.torso.global_position.distance_to(at) < r * 0.6:
		Knockback.push_only(source, Knockback.body_mass(source) * 1.5, source.torso.global_position - at, source.torso.global_position, "air")
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.distance_to(at) < r:
			p.vel = p.vel * 0.3 + (p.pos - at).normalized() * float(cfg.shot_mps)
			note("shot_down", p.pos)
	_loose(at, r)
	for c: Dictionary in charges:         # (one sets off the next)
		if _where(c).distance_to(at) < r * 1.1 and is_inf(float(c.wait)):
			c.wait = float(c.t) + float(cfg.chain_s)
			note("chain")


func _throw(f: Fighter, part: VoxelPart, at: Vector3, k: float) -> void:
	var way := part.global_position - at
	if way.length() < 0.3:
		way = flat_aim() + UP * 0.2
	way = way.normalized()
	if warded(f, way, part.global_position, "fire"):
		return
	blow(f, part, part.global_position - way * 0.2, way, budget * float(cfg.burn_k) * k, "fire", "burn", float(cfg.heat) * k)
	if f.state == "down":
		note("passed_over", f)
		return
	blow(f, part, part.global_position - way * 0.2, way, budget * float(cfg.blow_k) * k, "air", "blunt")
	var out := way.slide(UP).normalized() if way.slide(UP).length() > 0.1 else flat_aim()
	pay_off(f, out + UP * float(cfg.lift_k), float(cfg.recoil_mps) * sqrt(k), {"kind": "flame", "climb_s": 0.05, "burn_s": 0.6, "linger_s": 3.0, "top": 0.7}, "air")
	if f is Creature:
		f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))
	elif k > 0.5 and f.state == "stand" and not Knockback.guarded(f):
		var up := float(cfg.hop_mps) * sqrt(k)
		if not _outward.has(f):
			_outward[f] = {"dir": out, "speed": minf(float(cfg.recoil_mps) * sqrt(k), float(home.room.limits().dv_mps)), "end": age + up / 9.8}
		f.jump_t = maxf(f.jump_t, 2.0 * up / 9.8)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze and p.linear_velocity.y < up:
				p.apply_central_impulse(UP * p.mass * (up - maxf(0.0, p.linear_velocity.y)))
		note("thrown", f)


## The hot front carries him only on the way up. Make up the missing
## outward speed after his planted feet and the draw have taken their share.
func _ride_out(dt: float) -> void:
	for f in _outward.keys():
		var g: Dictionary = _outward[f]
		if retired or age >= float(g.end) or not is_instance_valid(f) or not home.can_hit(f) \
				or f.state != "stand" or DuelDodge.passing(f) or Knockback.guarded(f) \
				or not thing_ahead(f, g.dir, 0.45).is_empty():
			_outward.erase(f)
			continue
		var v: Vector3 = f.torso.linear_velocity.slide(UP)
		var need := float(g.speed) - v.dot(g.dir)
		if need > 0.0:
			carry(f, (v + (g.dir as Vector3) * need).limit_length(float(home.room.limits().dv_mps)), float(cfg.in_mps2), dt)


func _loose(at: Vector3, r: float) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = r
	q.shape = ball
	q.transform.origin = at
	q.collision_mask = MASK
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 12):
		var b := hit.collider as RigidBody3D
		if b != null and not b is VoxelPart and not b.freeze:
			b.sleeping = false
			b.apply_central_impulse(((b.global_position - at).normalized() + UP * 0.5) * b.mass * float(cfg.prop_mps))
		var thing := SolidPieces.breakable_of(hit.collider)
		if thing != null and not thing.broken:
			thing.struck(Growth.box_of(thing).get_center(), float(cfg.prop_J), (Growth.box_of(thing).get_center() - at).normalized())


# ------------------------------------------------------------------------------------------------ counters

func water(at: Vector3, r: float) -> void:
	for c: Dictionary in charges.duplicate():
		if _where(c).distance_to(at) < r + 0.5:
			charges.erase(c)
			note("doused", at)
			cue("steam_hiss", at)
			home.scar.smoke(_where(c), 0.5, 1.4)
	if not trap.is_empty() and (trap.at as Vector3).distance_to(at) < r + float(trap.r):
		trap = {}
		note("doused", at)


## Struck before its time it goes off where it is.
func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school in ["water", "ice"] or energy < 4.0:
		return
	for c: Dictionary in charges:
		if is_inf(float(c.wait)) and _where(c).distance_to(at) < r + 0.25:
			c.wait = float(c.t)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for c: Dictionary in charges:
		if c.on == null and near_flat(_where(c), at, float(cfg.trip_m) if is_inf(float(c.wait)) else float(c.r)):
			return _where(c)
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _ball(t: float, _v: float) -> Array:
	var out := []
	var r := by_size("ball_m") * 0.5
	for i in 30:
		var y := 1.0 - 2.0 * (i + 0.5) / 30.0
		var a := i * 2.39996 + t * 14.0
		out.append(VoxelShape.cube(Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * r, r * 0.62, HOT[1 + i % 3] if i % 3 else SOOT[0], 1.6 if i % 3 else 0.0))
	return out


## The coal of a charge, and the air that runs into it: short streaks from all sides, faster and faster.
func _coal(out: Array, c: Dictionary) -> void:
	var at := _where(c)
	var waits := is_inf(float(c.wait))
	var u := 0.25 + 0.1 * sin(age * 3.0 + float(c.n)) if waits else clampf(float(c.t) / maxf(0.05, float(c.wait)), 0.0, 1.0)
	var r := 0.15 * (1.1 - 0.45 * u) * (1.6 if c.has("great") else 1.0)
	for i in 16:
		var y := 1.0 - 2.0 * (i + 0.5) / 16.0
		var a := i * 2.39996 + age * 6.0
		out.append(VoxelShape.cube(at + Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)) * r, r * 0.8, HOT[clampi(3 - int(u * 3.0) + i % 2, 0, 4)], 1.7))
	var far := float(c.r) * (0.5 if waits else 1.1)
	for i in 10 if waits else 34:
		var y := 1.0 - 2.0 * (rnd(i, 3))
		var a := i * 2.39996
		var v := fposmod(rnd(i, 5) + age * (0.7 if waits else 2.6), 1.0)
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y * 0.5, sin(a) * sqrt(1.0 - y * y))
		for j in 2:
			out.append(VoxelShape.cube(at + d * far * (1.0 - v) * (1.0 + 0.09 * j), 0.05 + 0.03 * v, DUST[i % 3], 0.0))


## A mushroom: a ring of dust along the floor, a stem, and a cap that rolls over itself as it goes up.
func _mushroom(out: Array, c: Dictionary) -> void:
	var t := float(c.t)
	var u := clampf(t / float(cfg.cloud_s), 0.0, 1.0)
	var r := float(c.r)
	var at: Vector3 = c.at
	var id := int(c.n)
	var gone := clampf((1.0 - u) * 3.0, 0.0, 1.0)
	var base := ground(at) if not c.has("foot") else c.foot as Vector3
	if not c.has("foot"):
		c["foot"] = base if base.is_finite() else at
		base = c.foot
	var run := r * 1.25 * (1.0 - pow(1.0 - minf(1.0, t * 2.4), 3.0))
	if t < 0.75:
		for i in 54:
			var a := TAU * i / 54.0
			out.append(VoxelShape.cube(base + Vector3(cos(a), 0, sin(a)) * run * (0.93 + 0.1 * rnd(i, id)) + UP * (0.1 + 0.18 * rnd(i, 2) * minf(1.0, t * 5.0)), (0.12 + 0.14 * rnd(i, 3)) * (1.0 - t / 0.75), DUST[i % 3], 0.0))
	var rise := r * 1.05 * (1.0 - pow(1.0 - minf(1.0, t * 1.5), 2.0)) + 0.35 * t
	var cap := r * 0.52 * minf(1.0, 0.35 + t * 2.4)
	var heat := clampf(1.25 - t * 1.5, 0.0, 1.0)
	for i in 46:              # the stem
		var v := (i + 0.5) / 46.0
		var a := i * 2.39996 + t * 2.0
		var w := cap * lerpf(0.42, 0.24, v)
		var hot := heat - 0.5 * rnd(i, id) > 0.2
		out.append(VoxelShape.cube(base.lerp(base + UP * ((at.y - base.y) * 0.4 + rise), v) + Vector3(cos(a), 0, sin(a)) * w, (0.2 + 0.12 * rnd(i, 4)) * gone, HOT[2 + i % 3] if hot else SOOT[i % 4], 1.5 if hot else 0.0))
	var mid := base + UP * ((at.y - base.y) * 0.4 + rise)
	for i in 130:             # the cap: a ring that turns outside in
		var a := TAU * rnd(i, 1)
		var b := TAU * rnd(i, 2) - t * 4.5
		var tube := cap * 0.52
		var d := Vector3(cos(a), 0, sin(a))
		var p := mid + d * (cap * 0.62 + tube * cos(b)) + UP * (tube * sin(b) * 1.05)
		var hot := heat * 1.2 - 0.45 * rnd(i, 5) - 0.25 * sin(b) > 0.25
		out.append(VoxelShape.cube(p, (0.2 + 0.16 * rnd(i, 6)) * minf(1.0, r / 1.8) * gone, HOT[clampi(int(1.0 + rnd(i, 7) * 3.4 - heat), 0, 4)] if hot else SOOT[i % 4], 1.6 if hot else 0.0))


func paint(out: Array) -> void:
	for c: Dictionary in charges:
		_coal(out, c)
	for c: Dictionary in clouds:
		_mushroom(out, c)
	if not trap.is_empty():
		for i in 18:
			var a := TAU * i / 18.0
			out.append(VoxelShape.cube((trap.at as Vector3) + Vector3(cos(a), 0.0, sin(a)) * float(trap.r) * (0.5 if i % 2 else 0.85) + UP * 0.02, 0.12, SOOT[i % 4] if i % 3 else HOT[3], 0.0 if i % 3 else 1.3))
	if coat > 0.0:
		var i := 0
		for p: VoxelPart in source.parts:
			i += 1
			if is_instance_valid(p) and not p.severed and not p.missing and p != source.head:
				var a := age * 2.5 + i * 1.7
				out.append(VoxelShape.cube(p.global_position + Vector3(cos(a), 0.3 * sin(a * 1.3), sin(a)) * (p.half_ext.x + 0.12), 0.13, HOT[1 + i % 3], 1.6))
