extends "res://scripts/duel/pairs/pair_forms.gd"
## Water then Fire: STEAM, driven. The jet flashes to steam along its whole line, and the floor under that line opens in a row
## of vents that go up one after another behind it. A vent is a thin, fast column: it throws up what crosses it. A bolt that
## flies through the row is carried over your head, and a man who steps in it is off his feet for a moment. Dry: it wets nothing.
## Its cloud is thin; what counts is the lift. Air bends a column over, ice plugs a vent, a Ward takes the jet.
const RIM := [Color("3e434a"), Color("565d66"), Color("2c3036")]
const CORE := [Color("ffffff"), Color("eef6f8"), Color("d5e4ea")]
var vents: Array = []                # {at, wait, t, life, tall, k, plug, bent}
var mist: Steam
var chimney := {}
var _ball: SolidPieces.Piece
var _last := Vector3.INF             # where the bolt last opened a vent
var _tick := 0.0
var _times := {}                     # body -> how often one cast has lifted it
var _popped := {}                    # body -> when a column may lift it again


func start() -> void:
	mist = Steam.new(self)
	add_child(mist)
	super()


func release_look() -> Dictionary:
	return {"chunks": [CORE[0], CORE[2], Color("9fd6ea")], "sparks": [CORE[0], Color("7fd0ee")], "light": Color("bfe9f7"), "n": 14}


func busy() -> bool: return not vents.is_empty() or not chimney.is_empty() or not mist.parcels.is_empty() or (_ball != null and _ball.in_flight())


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	_last = feet_point() + flat_aim() * float(cfg.apart_m)
	_ball = throw_body("water", budget * float(cfg.jet_k), _met, _spear)
	cue("vent_out", ev.tip)


## Three short rows fan out before him.
func burst() -> void:
	var from := feet_point()
	for s in 3:
		var d := flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1))
		_line(from + d * 0.9, d, spec.radius_m * float(cfg.fan_k), 0.0)
	cue("vent_out", from)


func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		_open(foot, 0.05 * vents.size(), spec.duration_s, float(cfg.wall_tall_m), 1.0)
	cue("vent_out", spot_ahead())


func nova() -> void:
	for k in int(cfg.rings):
		var r := spec.radius_m * (k + 1.0) / float(cfg.rings)
		for foot: Vector3 in ring(6 + 4 * k, r, Vector3.INF, PI / (6 + 4 * k) * (k % 2)):      # (each ring stands in the gaps of the one inside it)
			_open(foot, 0.16 * k, float(cfg.vent_s), float(cfg.tall_m), 1.0)
	# (the wave breaks out where a boot weighs on the floor: he who has moved on when it comes is past it)
	for q: Array in near(feet_point() + UP * 0.4, spec.radius_m):
		var foot := ground(q[0].torso.global_position)
		if foot.is_finite():
			_open(foot, 0.16 * float(cfg.rings) * (foot - feet_point()).length() / spec.radius_m, float(cfg.vent_s), float(cfg.tall_m), 1.0)
	cue("vent_out", feet_point())


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("brand_rack", spot)


## A chimney of lime: it goes up on its own beat, and its foot throws whoever leans on it.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		chimney = {"at": spot, "next": age + 0.8, "left": int(cfg.chimney_n), "up": -1.0}
		cue("chunk_rise", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, _part: VoxelPart) -> void:
		coat = 0.0
		note("blew")
		var way := (-h.velocity).slide(UP).normalized()
		_line(feet_point() + way * 0.7, way, float(cfg.coat_m), 0.0)
		for foot: Vector3 in ring(6, 0.9):
			_open(foot, 0.0, float(cfg.vent_s) * 0.7, float(cfg.tall_m) * 0.7, 0.6))
	cue("steam_hiss", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ vents

func _open(at: Vector3, wait: float, life: float, tall: float, k: float) -> void:
	for v: Dictionary in vents:
		if (v.at as Vector3).distance_to(at) < float(cfg.apart_m) * 0.6:
			v.life = maxf(float(v.life), float(v.t) + life)
			return
	if vents.size() < int(cfg.vents_max):
		_toss(at)
		vents.append({"at": at, "wait": wait, "t": 0.0, "life": life, "tall": tall, "k": k, "plug": false, "bent": Vector3.ZERO, "n": vents.size() + cast_id})


func _line(from: Vector3, way: Vector3, far: float, wait: float) -> void:
	var n := int(far / float(cfg.apart_m))
	for i in n + 1:
		var foot := ground(from + way * float(cfg.apart_m) * i + UP * 0.3)
		if not foot.is_finite() or not sees(from + UP * 0.5, foot + UP * 0.5):
			return
		_open(foot, wait + 0.05 * i, float(cfg.vent_s), float(cfg.tall_m), 1.0)


func _met(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var at: Vector3 = hit.at
	mist.burst(at, 7, 2.2, 0.36, 0.8)
	cue("steam_hiss", at)
	if p.ward_hit:
		note("ward")
		return
	var foot := ground(at)
	if foot.is_finite():
		note("struck", at)
		_open(foot, 0.06, float(cfg.vent_s) * 1.4, float(cfg.tall_m) * 1.2, 1.5)
	var f: Fighter = hit.get("fighter")
	if f != null and home.can_hit(f):
		pay_off(f, ev.aim_dir.slide(UP) + UP * 0.25, float(cfg.recoil_mps), _look(), "water")


func _look() -> Dictionary:
	return {"kind": "plaster", "colors": [Color("e8b3a4"), Color("d98f80")], "fill": 0.14, "size": 0.045, "steam": 12, "climb_s": 0.1, "burn_s": 0.3, "linger_s": 1.6, "top": 1.0}


func _live(v: Dictionary) -> bool:
	return float(v.wait) <= 0.0 and not v.plug and float(v.t) < float(v.life)


## The height it blows to now: it leaps up past its mark, sinks to it, and dies down.
func _high(v: Dictionary) -> float:
	var t := float(v.t)
	var up := minf(1.0, t / 0.14) * (1.0 + 0.35 * maxf(0.0, 1.0 - t / 0.4))
	return float(v.tall) * up * clampf((float(v.life) - t) * 3.0, 0.0, 1.0)


func work(dt: float) -> void:
	if _ball != null and _ball.in_flight():
		while (_ball.pos - _last).slide(UP).length() > float(cfg.apart_m):
			_last += (_ball.pos - _last).slide(UP).normalized() * float(cfg.apart_m)
			var foot := ground(Vector3(_last.x, _ball.pos.y, _last.z))
			if foot.is_finite():
				_open(foot, float(cfg.lag_s), float(cfg.vent_s), float(cfg.tall_m), 1.0)
				_last.y = foot.y
	_tick -= dt
	var jet := stream(dt)
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_blast(jet)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		_open(at, 0.0, float(cfg.vent_s), float(cfg.tall_m) * 1.5, 2.2)
		for foot: Vector3 in ring(5, spec.radius_m * 0.6, at):
			_open(foot, 0.08, float(cfg.vent_s), float(cfg.tall_m), 1.0)
		cue("vent_out", at)
	if not chimney.is_empty():
		_chimney()
	for v: Dictionary in vents:
		var was := float(v.wait)
		v.wait = was - dt
		if float(v.wait) > 0.0:
			continue
		if was > 0.0 or float(v.t) == 0.0:
			splash(v.at, UP, 5, 3.4, 0.1, RIM)
			if int(v.n) % 3 == 0:
				home.play("vent_blow", v.at, int(v.n))
		v.t = float(v.t) + dt
		if _live(v):
			v["odd"] = not v.get("odd", false)      # (every second step is enough for a column 0.6 m wide)
			if v.odd:
				_lift(v)
			if fposmod(float(v.t) + int(v.n) * 0.13, 0.4) < dt:
				mist.puff(v.at + UP * _high(v) + v.bent, UP * 0.7 + (v.bent as Vector3) * 0.5, 0.34, 0.9)
	if retired:
		for v: Dictionary in vents:
			v.life = minf(float(v.life), float(v.t) + 0.3)
	vents = vents.filter(func(v): return float(v.t) < float(v.life))


## THE LIFT. What crosses the column is thrown up: a shot, a loose thing, a body.
func _lift(v: Dictionary) -> void:
	var at: Vector3 = v.at
	var tall := _high(v)
	var r := float(cfg.column_m)
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p != _ball and p.contacts == 0 and p.pos.y < at.y + tall and p.pos.y > at.y - 0.2:
			var near_ := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), Vector2(p.prev.x - p.vel.x * 0.01, p.prev.z - p.vel.z * 0.01), Vector2(p.pos.x, p.pos.z))
			if near_.distance_to(Vector2(at.x, at.z)) < r + p.radius and p.vel.y < float(cfg.shot_up_mps):
				p.vel.y = float(cfg.shot_up_mps)
				note("lifted_shot", p.pos)
				mist.burst(p.pos, 3, 1.4, 0.3, 0.6)
	for f: Fighter in others():
		var id := f.get_instance_id()
		if float(_popped.get(id, -1.0)) > age or int(_times.get(id, 0)) >= int(cfg.lifts_max):
			continue
		var part := brushes(f, Vector3(at.x, clampf(f.torso.global_position.y, at.y, at.y + tall), at.z), r + 0.12)
		if part == null and f is Creature:
			for k in 5:
				part = brushes(f, at + UP * tall * (k + 0.5) / 5.0, r + 0.1) if part == null else part
		if part == null:
			continue
		_popped[id] = age + float(cfg.again_s)
		_times[id] = int(_times.get(id, 0)) + 1
		if warded(f, UP, part.global_position, "water"):
			continue
		var k := float(v.k)
		var low := leg(f)
		var side_ := (f.torso.global_position - at).slide(UP)
		# (the column comes in from below: it scalds the leg first and throws the whole man)
		blow(f, low, low.global_position - UP * low.half_ext.y * 0.8, (side_ if side_.length() > 0.05 else flat_aim()).normalized() + UP, budget * float(cfg.scald_k) * k, "water")
		var side := (f.torso.global_position - at).slide(UP)
		_throw(f, (side.normalized() if side.length() > 0.05 else flat_aim()), k)
		home.play("vent_blow", at, cast_id + int(age * 7.0))


## Loose furniture and rubble over a new vent goes up with it, once.
func _toss(at: Vector3) -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = float(cfg.column_m) + 0.15
	q.shape = ball
	q.transform.origin = at + UP * 0.45
	q.collision_mask = MASK
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 6):
		var b := hit.collider as RigidBody3D
		if b != null and not b is VoxelPart and not b.freeze:
			b.sleeping = false
			b.apply_central_impulse(UP * b.mass * float(cfg.prop_mps))


func _throw(f: Fighter, side: Vector3, k: float) -> void:
	pay_off(f, side * 0.6 + UP, float(cfg.throw_mps) * sqrt(k), _look(), "water")
	if not f is Creature:
		var up := minf(float(cfg.hop_mps) * sqrt(k), float(cfg.hop_max_mps))
		f.jump_t = maxf(f.jump_t, 2.0 * up / 9.8)       # (his feet leave the floor as in a jump of his own: his legs do not hold him down)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and not p.freeze and p.linear_velocity.y < up:
				p.apply_central_impulse(UP * p.mass * (up - maxf(0.0, p.linear_velocity.y)))
	else:
		f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))
	note("lifted", f)


## The Beam keeps the whole lane open from his boots to where it lands.
func _blast(jet: Dictionary) -> void:
	var from := feet_point()
	var way := ((jet.to as Vector3) - from).slide(UP)
	_line(from + way.normalized() * 0.9, way.normalized(), maxf(0.0, way.length() - 0.9), 0.0)
	mist.puff((jet.to as Vector3) - jet.dir * 0.2, -jet.dir * 1.5 + UP, 0.32, 0.7)
	var f: Fighter = jet.hit.get("fighter")
	if f != null and home.can_hit(f) and not jet.hit.get("ward", false):
		blow(f, jet.hit.part, jet.to, jet.dir, budget * float(cfg.jet_k) * _tick / spec.duration_s, "water")
		note("struck", jet.to)
	if fposmod(held, 0.5) < _tick:
		cue("steam_hiss", jet.to)


func _chimney() -> void:
	if retired or age > spec.duration_s + 2.0 or int(chimney.left) <= 0:
		splash(chimney.at + UP * 0.7, UP, 24, 2.6, 0.17, RIM)
		chimney = {}
		return
	if age < float(chimney.next):
		return
	chimney.next = age + float(cfg.chimney_s)
	chimney.left = int(chimney.left) - 1
	var c: Vector3 = chimney.at
	cue("vent_out", c)
	mist.burst(c + UP * 1.5, 10, 3.0, 0.5, 1.2)
	var f := foe()
	var way := (f.torso.global_position - c).slide(UP).normalized() if f != null else flat_aim()
	_line(c + way * 0.8, way, float(cfg.chimney_m), 0.1)


# ------------------------------------------------------------------------------------------------ counters

func gust(at: Vector3, r: float) -> void:
	mist.scatter(at, r + 1.0)
	for v: Dictionary in vents:
		var d := ((v.at as Vector3) - at).slide(UP)
		if d.length() < r + 0.5:
			v.bent = d.normalized() * float(v.tall) * 0.7
			v.life = minf(float(v.life), float(v.t) + 0.5)
			note("bent", at)


## Ice plugs it: a white cork stands in the hole and no more comes out.
func cold(at: Vector3, r: float) -> void:
	for v: Dictionary in vents:
		if (v.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r + 0.3 and not v.plug:
			v.plug = true
			v.t = maxf(0.01, float(v.life) - 1.6)
			note("plugged", at)
			cue("ice_grow", at)


func water(_at: Vector3, _r: float) -> void: pass


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if not chimney.is_empty() and school in ["earth", "metal", "telekinesis"] and energy > 8.0 and at.distance_to(chimney.at + UP * 0.7) < r + 0.4:
		chimney.left = 0
		note("toppled", at)


func obscures(a: Vector3, b: Vector3) -> bool:
	var n := 0
	for v: Dictionary in vents:
		if _live(v):
			var p := Geometry3D.get_closest_points_between_segments(a, b, v.at, v.at + UP * _high(v))
			n += int(p[0].distance_to(p[1]) < float(cfg.column_m) * 1.2)
	return n >= int(cfg.hide_n) or mist.obscures(a, b)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for v: Dictionary in vents:
		if not v.plug and near_flat(v.at, at, float(cfg.column_m)):
			return v.at
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A long thin spear of water whose tail is already steam.
func _spear(t: float, _v: float) -> Array:
	var out := []
	var size := by_size("spear_m")
	for i in 16:
		var u := i / 15.0
		var w := size * (0.35 + 0.5 * sin(PI * minf(1.0, u * 1.5)))
		var a := t * 26.0 + i * 0.9
		out.append(VoxelShape.cube(Vector3(cos(a), sin(a), 0) * w * 0.35 + Vector3(0, 0, (u - 0.35) * size * 5.0), w, [Color("5fc0e6"), Color("9fdcf2"), Color("e6f8fd")][i % 3], 0.0, 1.0, 1.0))
	for i in 18:
		var u := fposmod(t * 3.4 + i * 0.171, 1.0)
		var a := i * 2.4
		out.append(VoxelShape.cube(Vector3(cos(a) * 0.1 * (1 + u), sin(a) * 0.1 * (1 + u) + 0.3 * u, size * 2.5 + 1.7 * u), size * 0.55 * (1.0 - u), CORE[i % 3], 0.0))
	return out


func paint(out: Array) -> void:
	for v: Dictionary in vents:
		_vent(out, v)
	if not trap.is_empty():
		# Six slits in the stone that breathe: the floor is about to open.
		for i in 6:
			var d := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
			for j in 5:
				out.append(VoxelShape.cube(trap.at + d * float(trap.r) * (0.25 + 0.16 * j) + UP * 0.015, 0.13, RIM[(i + j) % 3], 0.0))
			var u := fposmod(age * 0.9 + i * 0.17, 1.0)
			out.append(VoxelShape.cube(trap.at + d * float(trap.r) * 0.6 + UP * u * 0.5, 0.1 * (1.0 - u), CORE[i % 3], 0.0))
	if not chimney.is_empty():
		var k := clampf(age * 3.0, 0.0, 1.0)
		for j in 9:
			var r := lerpf(0.48, 0.2, j / 8.0)
			for i in 8:
				var a := TAU * i / 8.0 + j * 0.4
				out.append(VoxelShape.cube(chimney.at + Vector3(cos(a) * r, 0.17 * j * k, sin(a) * r), 0.19, [Color("cfc7b4"), Color("b3a88f"), Color("8f8672")][(i + j * 2) % 3], 0.0))
	if coat > 0.0:
		var c := feet_point()
		for i in 14:
			var u := fposmod(age * 1.9 + i * 0.071, 1.0)
			var d := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * 0.42
			out.append(VoxelShape.cube(c + d + UP * u * 0.8, 0.1 * (1.0 - u) + 0.02, CORE[i % 3], 0.0))
	if held >= 0.0:
		var hand := ev.caster.tip()
		var to: Vector3 = ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point
		var hit := SpellPhysics.beam_contact(hand, to, source)
		if not hit.is_empty():
			to = hit.at
		var n := mini(46, int(hand.distance_to(to) / 0.26))
		for i in n:
			var u := fposmod((i + age * 24.0) / n, 1.0)
			var a := i * 1.3 + age * 20.0
			out.append(VoxelShape.cube(hand.lerp(to, u) + Vector3(cos(a), sin(a), sin(a * 0.7)) * 0.05 * (1.0 + 2.0 * u), 0.12 + 0.1 * u, CORE[i % 3] if i % 2 else Color("8fd6ef"), 0.0, 1.0, 0.8))


## The hole's broken rim, and in it the column: cubes that race up it, thin at the foot and torn open at the head.
func _vent(out: Array, v: Dictionary) -> void:
	if float(v.wait) > 0.0:
		return
	var at: Vector3 = v.at
	var tall := _high(v)
	for i in 7:
		var a := TAU * i / 7.0 + int(v.n)
		out.append(VoxelShape.cube(at + Vector3(cos(a), 0.12, sin(a)) * 0.24, 0.12, RIM[i % 3], 0.0))
	if v.plug:
		for i in 7:
			out.append(VoxelShape.cube(at + Vector3(cos(i * 2.4) * 0.09, 0.07 * i, sin(i * 2.4) * 0.09), 0.2 - 0.018 * i, [Color("eafcff"), Color("b6f2ff"), Color("7fe3ff")][i % 3], 0.0, 1.0, 1.0))
		return
	if tall < 0.1:
		return
	var n := int(9.0 * float(v.tall))
	for i in n:
		var u := fposmod(float(i) / n + age * 2.7, 1.0)
		var a := i * 2.4 + age * 6.0
		var r := lerpf(0.05, 0.27, u * u)
		out.append(VoxelShape.cube(at + Vector3(cos(a) * r, tall * u, sin(a) * r) + (v.bent as Vector3) * u * u, lerpf(0.2, 0.15, u) * (1.0 - 0.6 * pow(u, 5.0)), CORE[i % 3], 0.0))
