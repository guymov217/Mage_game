extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice then Air: BLIZZARD, turning. The shard bursts and the wind in it stands up where it broke: a column of snow that turns on the
## spot. It takes whoever is in it round with it, half a turn, a turn, and lets him go sideways. Nobody sees out of it or into it.
## A shot that enters it comes out another way. It does not follow anybody. Its floor is ice.
const WHITE := [Color("fcfeff"), Color("e6f1f8"), Color("cfe2ee"), Color("b3cfe0")]
const SHARD := [Color("eafcff"), Color("7fe3ff"), Color("4cc7f0"), Color("2a93c9")]
var whirls: Array = []               # {at, r, tall, t, life, spin, on: Fighter or null, n}
var _ride := {}                      # id -> {t, w}
var _let := {}
var _bent := {}
var drag_ := {}                      # the Beam's own whirl


func start() -> void:
	make_ice(float(cfg.ice_s), 5.0)
	make_snow(_air)
	snow.drag = 9.0
	super()


func release_look() -> Dictionary:
	return {"chunks": [SHARD[0], SHARD[1], WHITE[1]], "sparks": [WHITE[0]], "shape": "shard", "light": SHARD[1], "n": 14}


func busy() -> bool:
	return age < 0.4 or not whirls.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func _stand(at: Vector3, r: float, tall: float, life: float, on: Fighter = null) -> Dictionary:
	var w := {"at": at, "r": r, "tall": tall, "t": 0.0, "life": life, "spin": 1.0 if (cast_id + whirls.size()) % 2 == 0 else -1.0, "on": on, "n": whirls.size(), "vel": Vector3.ZERO}
	whirls.append(w)
	if on == null:
		ice.pour(at, r * 0.95)
	cue("snow_wind", at)
	note("stands", at)
	return w


func bolt() -> void:
	throw_body("ice", budget * float(cfg.shard_k), _burst_open.bind(1.0), _shard.bind(1.0))
	cue("shard_out", ev.tip)


func burst() -> void:
	for s in 3:
		throw_body("ice", budget * float(cfg.shard_k) / 2.0, _burst_open.bind(0.6), _shard.bind(0.65), ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1)) - UP * 0.05)
	cue("shard_out", ev.tip)


## It stands where he looks and is dragged along the floor as his aim moves.
func beam() -> void:
	super()
	var at := ground(ev.lock_point)
	if at.is_finite():
		drag_ = _stand(at, by_size("whirl_m") * 0.9, float(cfg.tall_m), spec.duration_s + 0.4)


## Pillars of turning snow, shoulder to shoulder, each against its neighbour: they hand whoever walks in along the row.
func wall() -> void:
	lasting = true
	var feet := row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	for foot: Vector3 in feet:
		var w := _stand(foot, spec.radius_m * float(cfg.wall_k) / maxi(1, feet.size() - 1) * 1.05, float(cfg.tall_m), spec.duration_s)
		w.spin = 1.0 if whirls.size() % 2 == 0 else -1.0


## Round himself: it hides him and goes where he goes, and whoever is too near is swept off.
func nova() -> void:
	_stand(feet_point(), spec.radius_m * float(cfg.nova_k), float(cfg.tall_m), float(cfg.nova_s), source)
	for q: Array in near(feet_point() + UP * 0.5, spec.radius_m):
		var way: Vector3 = (q[0].torso.global_position - feet_point()).slide(UP).normalized()
		if not warded(q[0], way, q[2].global_position, "air"):
			_bite(q[0], way.cross(UP) + way * 0.4, 0.5, q[2])


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("ice_grow", spot)


## A tall one that stays: it takes loose things and whoever comes close, again and again, for as long as it stands.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		_stand(spot, by_size("whirl_m") * float(cfg.raise_k), float(cfg.tall_m) * 1.5, spec.duration_s)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		var way := (-h.velocity).slide(UP).normalized()
		throw_body("ice", budget * 0.3, _burst_open.bind(0.5), _shard.bind(0.5), part.global_position + way * 0.55, way))
	cue("snow_wind", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ the whirl

func _burst_open(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	cue("ice_crack", hit.at)
	splash(hit.at, hit.get("normal", UP), 12, 3.4, 0.1, SHARD, 0.0, 1.0)
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	var at := ground(f.torso.global_position if f != null and not f is Creature else hit.at)
	if at.is_finite():
		_stand(at, by_size("whirl_m") * lerpf(0.55, 1.0, (k - 0.5) * 2.0) if k < 1.0 else by_size("whirl_m"), float(cfg.tall_m) * lerpf(0.8, 1.0, k), float(cfg.stand_s) * lerpf(0.7, 1.0, k))
	if f != null and home.can_hit(f):
		note("struck", f)
		pay_off(f, p.vel.slide(UP), float(cfg.recoil_mps) * sqrt(k), {"kind": "smoulder", "climb_s": 0.02, "burn_s": 0.1, "linger_s": 0.3}, "ice")


## The speed of the air at `at` inside whirl `w`: round the middle, quickest at two thirds, and a little up.
func _turns(w: Dictionary, at: Vector3) -> Vector3:
	var d := (at - (w.at as Vector3)).slide(UP)
	var u := d.length() / float(w.r)
	if u > 1.15 or u < 0.02 or at.y > (w.at as Vector3).y + float(w.tall) + 0.3:
		return Vector3.ZERO
	return UP.cross(d.normalized()) * float(w.spin) * float(cfg.turn_mps) * clampf(1.4 * u * (1.6 - u), 0.25, 1.0)


func _air(p: Dictionary) -> Vector3:
	for w: Dictionary in whirls:
		if int(p.get("n", 0)) % whirls.size() == int(w.n) % whirls.size():
			var d := ((p.at as Vector3) - (w.at as Vector3)).slide(UP)
			var v := _turns(w, p.at) * 1.5
			var want := float(w.r) * (0.45 + 0.5 * rnd(int(p.n), 6))
			return v + d.normalized() * (want - d.length()) * 5.0 + UP * (0.5 + 0.6 * rnd(int(p.n) + 9, 6)) + (w.vel as Vector3)
	return Vector3.DOWN * 0.8


func work(dt: float) -> void:
	var jet := stream(dt)
	if not drag_.is_empty():
		if jet.is_empty():
			drag_.life = minf(float(drag_.life), float(drag_.t) + 0.35)
			drag_ = {}
		else:
			var goal := ground(jet.to)
			if goal.is_finite():
				var was: Vector3 = drag_.at
				drag_.at = was.move_toward(goal, float(cfg.drag_mps) * dt)
				drag_.vel = ((drag_.at as Vector3) - was) / dt
				if fposmod(held, 0.25) < dt:
					ice.pour(drag_.at, float(drag_.r) * 0.7)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_stand(at, by_size("whirl_m"), float(cfg.tall_m), float(cfg.stand_s))
		_bite(f, flat_aim(), 0.6, leg(f))
	for w: Dictionary in whirls:
		w.t = float(w.t) + dt
		if retired:
			w.life = minf(float(w.life), float(w.t) + 0.3)
		if w.on != null and is_instance_valid(w.on) and w.on.alive:
			w.at = feet_point()
			w.vel = (w.on as Fighter).torso.linear_velocity.slide(UP)
		_sweep(w, dt)
		_emit(w)
	whirls = whirls.filter(func(w): return float(w.t) < float(w.life))
	for id: int in _ride.keys():
		if float(_ride[id].seen) < age - 0.05:
			_fling_off(id)


func _emit(w: Dictionary) -> void:
	if vox == null or float(w.t) > float(w.life) - 0.3:
		return
	for i in maxi(1, int(float(cfg.flakes) / whirls.size())):
		var a := rng.randf() * TAU
		snow.flake((w.at as Vector3) + Vector3(cos(a), 0, sin(a)) * float(w.r) * (0.4 + 0.6 * rng.randf()) + UP * rng.randf() * float(w.tall), Vector3.ZERO, 0.09 + 0.13 * rng.randf() * rng.randf(), 0.7 + 0.5 * rng.randf())


## What is in it goes round with it: a man, a beast by its share, a loose thing, a shot.
func _sweep(w: Dictionary, dt: float) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if flat_gap(f, w.at) > float(w.r) or f.torso.global_position.y > (w.at as Vector3).y + float(w.tall) + 0.6 or float(_let.get(id, -9.0)) > age - float(cfg.again_s):
			continue
		if not _ride.has(id):
			var way := _turns(w, f.torso.global_position).normalized()
			if warded(f, way if way.length() > 0.5 else flat_aim(), f.torso.global_position, "air") or DuelDodge.passing(f):
				continue
			_ride[id] = {"f": f, "t": 0.0, "seen": age, "v": Vector3.ZERO, "went": 0.0}
			note("taken_round", f)
			_bite(f, way if way.length() > 0.5 else flat_aim(), float(cfg.swirl_k), f.torso if not f is Creature else brushes(f, (w.at as Vector3) + UP * 0.7, 99.0))
			var secs := float(cfg.ride_s)
			if not told.has("slowed") and RuneTrap.claim_control(f, secs):
				note("slowed", f)
				f.slow(secs, float(cfg.ride_slow))
			if f is Creature:
				f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))
		var r: Dictionary = _ride[id]
		r.t = float(r.t) + dt
		r.seen = age
		if float(r.t) > float(cfg.ride_s):
			_fling_off(id)
			continue
		var v := _turns(w, f.torso.global_position)
		if v.length() < 0.2:
			v = flat_aim().cross(UP) * float(cfg.turn_mps) * 0.4
		# (and a little to the middle, or the first quarter turn would throw him out)
		var d := ((w.at as Vector3) - f.torso.global_position).slide(UP)
		v = v * float(cfg.man_k) + d * float(cfg.hold_k)
		r.v = v
		r.went = float(r.went) + v.length() * dt
		carry(f, v + (w.vel as Vector3) * 0.8, float(cfg.carry_mps2), dt)
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.caster == source or p.pos.y > (w.at as Vector3).y + float(w.tall):
			continue
		if (p.pos - (w.at as Vector3)).slide(UP).length() < float(w.r):
			p.vel = p.vel.rotated(UP, float(w.spin) * float(cfg.bend_rad_s) * dt)
			if not _bent.has(p.id):
				_bent[p.id] = true
				note("bent_shot", p.pos)
	if fposmod(float(w.t), 0.2) < dt:
		_loose(w)


## Loose furniture and rubble goes round as well.
func _loose(w: Dictionary) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = float(w.r)
	q.shape = ball
	q.transform.origin = (w.at as Vector3) + UP * 0.6
	q.collision_mask = MASK
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var b := hit.collider as RigidBody3D
		if b != null and not b is VoxelPart and not b.freeze:
			b.sleeping = false
			b.apply_central_impulse((_turns(w, b.global_position) - b.linear_velocity.slide(UP)).limit_length(1.6) * b.mass + UP * b.mass * 0.5)


func _bite(f: Fighter, way: Vector3, k: float, part: VoxelPart) -> void:
	if is_instance_valid(part):
		eats(blow(f, part, part.global_position - way.normalized() * 0.2, way, budget * k, "ice", "blunt"), float(cfg.sting_m))
		snow.pack(f, -way.slide(UP).normalized(), 0.3, 2.0)


## It lets him go: sideways, the way he was going round.
func _fling_off(id: int) -> void:
	var r: Dictionary = _ride[id]
	_ride.erase(id)
	_let[id] = age
	if is_instance_valid(r.f) and r.f.alive and home.can_hit(r.f) and (r.v as Vector3).length() > 0.3:
		note("flung", r.f)
		pay_off(r.f, (r.v as Vector3).slide(UP).normalized() + UP * 0.15, float(cfg.fling_mps), {"kind": "smoulder", "climb_s": 0.02, "burn_s": 0.1, "linger_s": 0.3}, "air")


# ------------------------------------------------------------------------------------------------ counters

func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	for w: Dictionary in whirls:
		if near_flat(w.at, at, float(w.r)):
			w.life = minf(float(w.life), float(w.t) + 0.35)
			note("melted", at)


func gust(at: Vector3, _r: float) -> void:
	for w: Dictionary in whirls:
		if near_flat(w.at, at, float(w.r)):
			w.life = minf(float(w.life), float(w.t) + 0.3)
			note("scattered", at)


## Out of it, into it or through it: a wall of white.
func obscures(a: Vector3, b: Vector3) -> bool:
	for w: Dictionary in whirls:
		var c := Vector2((w.at as Vector3).x, (w.at as Vector3).z)
		var p := Geometry2D.get_closest_point_to_segment(c, Vector2(a.x, a.z), Vector2(b.x, b.z))
		if p.distance_to(c) < float(w.r) * 0.8 and minf(a.y, b.y) < (w.at as Vector3).y + float(w.tall) and float(w.t) > 0.25:
			return true
	return false


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for w: Dictionary in whirls:
		if near_flat(w.at, at, float(w.r)):
			return w.at
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A shard with a ring of snow already turning round it.
func _shard(t: float, _v: float, k: float) -> Array:
	var out := []
	var s := by_size("shard_m") * k
	for i in 13:
		var u := i / 12.0
		var w := s * 0.17 * (1.0 - absf(u - 0.55) * 1.7)
		for c in 3:
			var a := TAU * c / 3.0
			out.append(VoxelShape.cube(Vector3(cos(a) * w, sin(a) * w, (u - 0.4) * s), maxf(0.05, w * 1.35), SHARD[(i + c) % 4], 0.0, 1.0, 1.0))
	for i in 20:
		var a := t * 16.0 + TAU * i / 20.0 * 2.0
		var u := i / 19.0
		out.append(VoxelShape.cube(Vector3(cos(a) * (0.18 + 0.2 * u), sin(a) * (0.18 + 0.2 * u), (u - 0.1) * s * 1.6), 0.09, WHITE[i % 3], 0.0))
	return out


## Three bands of packed snow wound up the column, wide at the head; the loose flakes are the Snow's own.
func paint(out: Array) -> void:
	for w: Dictionary in whirls:
		var grow := clampf(float(w.t) * 4.5, 0.0, 1.0)
		var left := clampf((float(w.life) - float(w.t)) * 3.0, 0.0, 1.0)
		var tall := float(w.tall) * grow
		var own: bool = w.on != null and w.on == source and ev.caster.f.slot == 0
		var n := int((46 if not own else 24) * float(w.tall) / 2.4)
		for band in 3:
			for i in n:
				var u := float(i) / n
				var a := float(w.spin) * (age * float(cfg.turn_mps) / float(w.r) * 1.6 + u * 6.5) + TAU * band / 3.0
				var r := float(w.r) * lerpf(0.55, 1.0, sqrt(u)) * (1.0 + 0.05 * sin(i * 1.7 + age * 6.0))
				var s := lerpf(0.17, 0.27, u) * left * (0.75 + 0.5 * rnd(i, band))
				out.append(VoxelShape.cube((w.at as Vector3) + Vector3(cos(a) * r, tall * u + 0.08, sin(a) * r), s, WHITE[clampi(int((1.0 - u) * 2.2 + rnd(i, band + 4) * 1.4), 0, 3)], 0.0))
	if not trap.is_empty():
		for i in 26:
			var u := i / 25.0
			var a := u * 9.0 + age * 1.2
			out.append(VoxelShape.cube((trap.at as Vector3) + Vector3(cos(a), 0, sin(a)) * float(trap.r) * u + UP * 0.02, 0.12, WHITE[i % 3], 0.0))
	if coat > 0.0:
		var c := feet_point()
		for i in 30:
			var u := i / 29.0
			var a := age * 7.0 + u * 11.0
			out.append(VoxelShape.cube(c + Vector3(cos(a) * 0.52, 0.15 + 1.35 * u, sin(a) * 0.52), 0.11, WHITE[i % 3], 0.0))
