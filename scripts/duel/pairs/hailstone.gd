extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice then Earth: HAILSTONE. A stone in a coat of ice. It bounces: off the floor, off a wall, round a corner, and every knock costs it
## ice. On a body the coat bursts and bites, and the bare stone goes on, up and over, and comes down on his head. A Ward in front of him
## does not cover that. The stones stay where they come to rest and roll under the boots of whoever runs over them.
const ICE := [Color("eafcff"), Color("cfeef8"), Color("a6ddf0"), Color("7cc8e6")]
const STONE := [Color("6d6a68"), Color("585553"), Color("827e7a")]
var laid: Array = []                 # stones at rest: {at, t, r}
var cloud: Array = []                # stones yet to fall: {at, wait, k}
var curtain := {}                    # the wall: {a, b}
var cairn := {}                      # {at, t}
var tossed: Array = []               # stones on their way up from a body: {p, f}
var _tick := 0.0
var _n := 0
var _slipped := {}


func release_look() -> Dictionary:
	return {"chunks": [ICE[1], STONE[0], ICE[3]], "sparks": [ICE[0]], "light": ICE[2], "n": 16}


func busy() -> bool:
	return age < 0.4 or not laid.is_empty() or not cloud.is_empty() or not curtain.is_empty() or not cairn.is_empty()


# ------------------------------------------------------------------------------------------------ the stone

## One stone. `k` its share of the cast, `coat_` how much ice is left on it (0: bare), `left` how often it may still bounce.
func _stone(from: Vector3, vel: Vector3, k: float, coat_: float, left: int, over: Fighter = null) -> void:
	if thrown.size() >= int(cfg.flying_max):
		return
	var p := throw_body("ice" if coat_ > 0.0 else "earth", budget * k * (float(cfg.first_k) if coat_ > 0.0 else 1.0), _knock.bind(k, coat_, left), _look.bind(coat_, k), from, vel.normalized(), vel.length())
	if p == null:
		return
	p.g = 9.8
	p.kind = "blunt"
	if over != null:
		p.set_meta(&"second", true)
		tossed.append({"p": p, "f": over})


func _knock(p: SolidPieces.Piece, hit: Dictionary, k: float, coat_: float, left: int) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	var v := p.vel
	p.state = SolidPieces.GONE
	var at: Vector3 = hit.at
	var out: Vector3 = hit.get("normal", -v.normalized())
	home.play("rock_knock", at, cast_id + _n)
	_n += 1
	splash(at, out, 3 + int(7 * coat_), 2.6, 0.08, ICE if coat_ > 0.0 else STONE, 0.0, 1.0)
	if p.ward_hit:
		note("ward")
		_stone(at + out * 0.2, _off(v, out) + UP * 2.0, k * 0.5, coat_ * 0.5, 1)
		return
	var f: Fighter = hit.get("fighter")
	if f == null or not home.can_hit(f):
		if left > 0 and v.length() > float(cfg.rest_mps):
			note("bounced", at)
			_stone(at + out * float(cfg.off_m), _off(v, out), k, maxf(0.0, coat_ - float(cfg.shed_k)), left - 1)
		else:
			_lay(at + out * 0.05)
		return
	if p.has_meta(&"second"):
		note("came_down", f)
		cue("chunk_rise", at)
		f.daze_t = maxf(f.daze_t, float(cfg.daze_s))
		_stone(at + UP * 0.2, (v.slide(UP) * 0.3 + UP * 1.8), k * 0.3, 0.0, 1)
		return
	var way := v.slide(UP).normalized() if v.slide(UP).length() > 0.5 else flat_aim()
	note("struck", f)
	if coat_ > 0.0:
		cue("ice_crack", at)
		eats(blow(f, hit.part, at, v.normalized(), budget * k * float(cfg.bite_k), "ice", "stab"), float(cfg.bite_m) * sqrt(k))
	pay_off(f, way, float(cfg.recoil_mps) * sqrt(k), {"kind": "smoulder", "climb_s": 0.02, "burn_s": 0.1, "linger_s": 0.4}, "earth")
	# Up, over, and down on the crown of his head: where he will have been pushed to by then.
	if k >= float(cfg.second_k):
		var up := float(cfg.toss_mps)
		_stone(at + out * 0.25 + UP * 0.15, way * 1.2 + UP * up, k * float(cfg.down_k), 0.0, 1, f)


## The stone that went up off him goes along with him as long as it rises. From its highest point on it only falls: who sees it there steps aside.
func _steer() -> void:
	for q: Dictionary in tossed:
		var p: SolidPieces.Piece = q.p
		var f: Fighter = q.f
		if p.in_flight() and p.age > float(cfg.settle_s) and p.vel.y > 0.0 and is_instance_valid(f) and f.alive:
			var head: Vector3 = f.head.global_position if is_instance_valid(f.head) and not f is Creature else f.torso.global_position + UP * f.torso.half_ext.y
			var t := (p.vel.y + sqrt(maxf(0.5, p.vel.y * p.vel.y - 19.6 * (head.y + 0.1 - p.pos.y)))) / 9.8
			var to := head + f.torso.linear_velocity.slide(UP) * float(cfg.drift_s)
			p.vel = ((to - p.pos).slide(UP) / t).limit_length(float(cfg.follow_mps)) + UP * p.vel.y
	tossed = tossed.filter(func(q): return q.p.in_flight())


func _off(v: Vector3, out: Vector3) -> Vector3:
	return v.bounce(out.normalized()) * float(cfg.bounce_k) if v.dot(out) < 0.0 else v * float(cfg.bounce_k)


func _lay(at: Vector3) -> void:
	var foot := ground(at + UP * 0.1)
	if foot.is_finite() and laid.size() < int(cfg.laid_max):
		laid.append({"at": foot, "t": 0.0, "n": _n, "v": Vector3.ZERO})


# ------------------------------------------------------------------------------------------------ forms

func _throw(dir: Vector3, k: float, left := -1) -> void:
	_stone(ev.tip, dir * float(cfg.mps) + UP * float(cfg.up_mps), k, 1.0, int(cfg.bounces) if left < 0 else left)


func bolt() -> void:
	_throw(ev.aim_dir, 1.0)
	cue("rock_roll", ev.tip)


## Five low ones that skip over the floor.
func burst() -> void:
	for s in 5:
		var d := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 2) * 0.5)
		_stone(ev.tip, (d - UP * 0.16 * (s % 2)).normalized() * float(cfg.mps), 0.34, 1.0, 3)
	cue("rock_roll", ev.tip)


func beam() -> void:
	super()
	cue("rock_roll", ev.tip)


## A curtain of falling hail. What crosses it is beaten down to the floor, a shot or a man.
func wall() -> void:
	var feet := row(2, spec.radius_m * float(cfg.wall_k))
	if feet.size() == 2:
		lasting = true
		curtain = {"a": feet[0], "b": feet[1]}
		cue("ice_grow", spot_ahead())


func nova() -> void:
	var c := feet_point()
	var i := 0
	for q in 3:
		for foot: Vector3 in ring(5 + 4 * q, spec.radius_m * (0.34 + 0.3 * q), Vector3.INF, 0.4 * q):
			i += 1
			cloud.append({"at": foot, "wait": 0.12 + 0.16 * q + 0.05 * rnd(i, 3), "k": 0.3})
	for w: Array in near(c + UP * 0.5, spec.radius_m):
		var under := Vector3(w[0].torso.global_position.x, c.y, w[0].torso.global_position.z)
		for j in 3:
			cloud.append({"at": under, "wait": 0.14 + 0.16 * j, "k": 0.34, "on": w[0]})
	cue("ice_grow", c)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("chunk_rise", spot)


## A heap of them, piled as high as a man's belt. The first who comes near, or the first blow, brings it down at him.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		cairn = {"at": spot, "t": 0.0}
		cue("chunk_rise", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		var way := (-h.velocity).slide(UP).normalized()
		for i in 3:
			_stone(part.global_position + way * 0.55, way.rotated(UP, 0.2 * (i - 1)) * float(cfg.mps) * 0.7 + UP * 1.0, 0.25, 0.6, 2))
	cue("ice_grow", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ each step

func work(dt: float) -> void:
	thrown = thrown.filter(func(p): return p.in_flight())
	for p: SolidPieces.Piece in thrown:
		if p.age > float(cfg.fly_s):
			p.state = SolidPieces.GONE
	_steer()
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		var d: Vector3 = (jet.dir as Vector3).rotated(UP, 0.05 * sin(age * 19.0))
		_stone(jet.from, d * float(cfg.mps) * 1.1 + UP * 0.6, _tick / spec.duration_s * 1.2, 0.7, 2)
		if fposmod(held, 0.36) < _tick:
			cue("rock_roll", jet.from)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		cue("ice_grow", at + UP * 2.0)
		for i in 6:
			cloud.append({"at": at + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.25 * i / 5.0, "wait": 0.05 + 0.09 * i, "k": 0.3, "on": f})
	for c: Dictionary in cloud:
		c.wait = float(c.wait) - dt
		if float(c.wait) <= 0.0:
			var foot: Vector3 = c.at
			if c.has("on") and is_instance_valid(c.on) and c.on.alive:
				foot += (c.on.torso.global_position - foot).slide(UP).limit_length(0.9)
			_drop(foot, float(c.k))
	cloud = cloud.filter(func(c): return float(c.wait) > 0.0)
	if not curtain.is_empty():
		_hail(dt)
	if not cairn.is_empty():
		_heap(dt)
	_roll_under(dt)


## Out of the air over `foot`, as high as the room allows.
func _drop(foot: Vector3, k: float) -> void:
	var top := float(cfg.sky_m)
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(foot + UP * 0.6, foot + UP * top, MASK))
	if not hit.is_empty():
		top = maxf(1.2, (hit.position as Vector3).y - foot.y - 0.3)
	_stone(foot + UP * top, UP * -float(cfg.fall_mps) + Vector3(rnd(_n, 2) - 0.5, 0, rnd(_n, 3) - 0.5) * 1.2, k, 1.0, 1)


func _hail(dt: float) -> void:
	var a: Vector3 = curtain.a
	var b: Vector3 = curtain.b
	if retired or age > spec.duration_s:
		curtain = {}
		return
	curtain["next"] = float(curtain.get("next", 0.0)) - dt
	if float(curtain.next) <= 0.0:
		curtain.next = float(cfg.hail_s)
		_n += 1
		_drop(a.lerp(b, rnd(_n, 5)), float(cfg.hail_k))
	var way := (b - a).normalized()
	for p: SolidPieces.Piece in court.solid.live():
		if not p.in_flight() or p.caster == source or p.has_meta(&"downed"):
			continue
		var on := (p.pos - a).dot(way)
		if on > -0.2 and on < a.distance_to(b) + 0.2 and absf((p.pos - a).dot(way.cross(UP))) < 0.4 and p.pos.y - a.y < float(cfg.sky_m):
			p.set_meta(&"downed", true)
			p.vel = p.vel * 0.45 + UP * -float(cfg.beat_mps)
			note("downed_shot", p.pos)
			splash(p.pos, UP, 10, 2.4, 0.1, ICE, 0.0, 1.0)
			home.play("rock_knock", p.pos, _n)


func _heap(dt: float) -> void:
	cairn.t = float(cairn.t) + dt
	var at: Vector3 = cairn.at
	var by: Fighter = null
	for f: Fighter in others():
		if flat_gap(f, at) < float(cfg.heap_near_m):
			by = f
	if float(cairn.t) < 0.5 or (by == null and float(cairn.t) < float(cfg.heap_s) and not cairn.has("hit") and not retired):
		return
	cairn = {}
	note("came_apart")
	cue("chunk_rise", at)
	var prey: Fighter = by if by != null else foe()
	var way := (prey.torso.global_position - at).slide(UP).normalized() if prey != null else flat_aim()
	for i in 9:
		var d := way.rotated(UP, (i - 4) * 0.16)
		_stone(at + UP * (0.35 + 0.1 * (i % 4)) + d * 0.45, d * float(cfg.mps) * (0.55 + 0.06 * (i % 3)) + UP * (1.0 + i % 3), 0.28, 0.8, 3)


## Stones underfoot: whoever runs over them loses his step, once for each cast.
func _roll_under(dt: float) -> void:
	for s: Dictionary in laid:
		s.t = float(s.t) + dt
		if (s.v as Vector3).length() > 0.1:
			s.at += (s.v as Vector3) * dt
			s.v = (s.v as Vector3).move_toward(Vector3.ZERO, 4.0 * dt)
	laid = laid.filter(func(s): return float(s.t) < float(cfg.laid_s) and not (retired and float(s.t) > 1.0))
	if laid.is_empty():
		return
	for f: Fighter in others():
		var v := f.torso.linear_velocity.slide(UP)
		if v.length() < float(cfg.trip_mps) or _slipped.has(f.get_instance_id()) or f.in_air():
			continue
		for s: Dictionary in laid:
			if flat_gap(f, s.at) < float(cfg.trip_m) and float(s.t) > 0.2:
				_slipped[f.get_instance_id()] = true
				s.v = v * 1.4
				f.slow(float(cfg.trip_s), 0.4)
				if f is Creature:
					f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))
				Knockback.push_only(f, Knockback.body_mass(f) * 1.2 * home.room.yields(f), v.normalized(), f.torso.global_position, "earth")
				note("slipped", f)
				home.play("rock_knock", s.at, _n)
				break


# ------------------------------------------------------------------------------------------------ counters

## Fire takes the coat: what still flies is a bare stone.
func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in court.solid.live():
		if p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == self and p.in_flight() and p.pos.distance_to(at) < r:
			p.vel *= 0.6
			note("bare", at)
	if not curtain.is_empty() and Geometry3D.get_closest_point_to_segment(at, curtain.a, curtain.b).distance_to(at) < r + 0.6:
		curtain = {}
		note("melted", at)


func gust(at: Vector3, r: float) -> void:
	for s: Dictionary in laid:
		var d := ((s.at as Vector3) - at).slide(UP)
		if d.length() < r + 0.6:
			s.v = d.normalized() * 4.0
			note("blown", at)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if not cairn.is_empty() and school != "ice" and energy > 1.0 and at.distance_to((cairn.at as Vector3) + UP * 0.5) < r + 0.2:
		cairn["hit"] = true


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if not cairn.is_empty() and near_flat(cairn.at, at, float(cfg.heap_near_m)):
		return cairn.at
	if not curtain.is_empty():
		var p := Geometry3D.get_closest_point_to_segment(at, curtain.a, curtain.b)
		return p if near_flat(p, at, 0.5) else Vector3.INF
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## Rounded lumps of milky ice round a grey heart that shows through where it has been knocked off.
func _look(t: float, _v: float, coat_: float, k: float) -> Array:
	return _ball(Vector3.ZERO, by_size("stone_m") * clampf(sqrt(k), 0.42, 1.0), coat_, Basis(Vector3(0.6, 0.8, 0.0).normalized(), t * 9.0), 1)


func _ball(at: Vector3, r: float, coat_: float, turn: Basis, id: int) -> Array:
	var out := []
	var core := r * 0.62
	for i in 20:
		var a := i * 2.39996
		var y := 1.0 - 2.0 * (i + 0.5) / 20.0
		var f := sqrt(1.0 - y * y)
		var d := turn * Vector3(cos(a) * f, y, sin(a) * f)
		if rnd(i, id) < coat_:
			out.append(VoxelShape.cube(at + d * r * 0.74, r * 0.62, ICE[i % 4], 0.0, 1.0, 1.0))
		elif i % 2 == 0:
			out.append(VoxelShape.cube(at + d * core * 0.6, core * 0.95, STONE[i % 3], 0.0))
	return out


func paint(out: Array) -> void:
	for s: Dictionary in laid:
		var k := clampf((float(cfg.laid_s) - float(s.t)) * 2.0, 0.0, 1.0)
		out.append_array(_ball((s.at as Vector3) + UP * 0.09, 0.12 * k, 0.45, Basis(Vector3.RIGHT, float(s.n) + float(s.t) * (s.v as Vector3).length() * 6.0), int(s.n)).filter(func(c): return float(c[1]) > 0.0))
	for c: Dictionary in cloud:
		out.append_array(_ball((c.at as Vector3) + UP * float(cfg.sky_m), 0.14, 1.0, Basis.IDENTITY, 3))
	if not trap.is_empty():
		for i in 12:
			var a := i * 2.4
			out.append_array(_ball((trap.at as Vector3) + Vector3(cos(a), 0, sin(a)) * float(trap.r) * sqrt(i / 12.0), 0.1, 0.4, Basis(UP, a), i))
	if not cairn.is_empty():
		var n := 0
		var shown := int(clampf(float(cairn.t) * 4.0, 0.0, 1.0) * 20.0)
		for row_ in 4:
			var m := [8, 6, 4, 2][row_] as int
			for i in m:
				n += 1
				if n <= shown:
					var a := TAU * i / m + row_ * 0.5
					out.append_array(_ball((cairn.at as Vector3) + Vector3(cos(a), 0, sin(a)) * [0.5, 0.36, 0.22, 0.09][row_] + UP * (0.17 + 0.27 * row_), 0.2, 0.75, Basis(UP, a), n))
	if not curtain.is_empty():       # (between the real stones, the small stuff that only stings)
		for i in 70:
			var u := fposmod(rnd(i, 2) + age * (1.5 + 0.5 * rnd(i, 4)), 1.0)
			var at := (curtain.a as Vector3).lerp(curtain.b, rnd(i, 1)) + UP * float(cfg.sky_m) * (1.0 - u)
			out.append(VoxelShape.cube(at, 0.085, ICE[i % 4], 0.0, 1.0, 1.0))
			out.append(VoxelShape.cube(at + UP * 0.13, 0.05, ICE[0], 0.0, 1.0, 1.0))
	if coat > 0.0:
		var n := 0
		for p: VoxelPart in source.parts:
			n += 1
			if is_instance_valid(p) and not p.severed and not p.missing and p != source.head:
				var tr := p.global_transform.orthonormalized()
				for i in 3:
					var a := TAU * rnd(n * 3 + i, 1)
					out.append_array(_ball(tr * Vector3(cos(a) * p.half_ext.x, lerpf(-0.6, 0.6, i / 2.0) * p.half_ext.y, sin(a) * p.half_ext.z), 0.075, 0.6, tr.basis, n + i))
