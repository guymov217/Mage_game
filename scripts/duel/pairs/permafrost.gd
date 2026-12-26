extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth then Ice: PERMAFROST. The frost goes through the floor. Where the rock comes down the ground cracks, and the crack runs on, heaving
## slabs of frozen earth up on both sides, whether the rock met anybody or not. Whoever has a boot on it when it passes is planted: the
## soil closes round his feet and sets. He can turn, draw and ward himself, and no blow moves him: it twists him where he stands.
## When he comes loose the ground comes with him: clods on both boots, and a hole behind him.
const SOIL := [Color("4e4238"), Color("64564a"), Color("3a312a"), Color("7a6a5b")]
const RIME := [Color("dff3fa"), Color("a9d8e8"), Color("7fbdd4")]
var rifts: Array = []                # {at, dir, left, laid, mps, turn, n}
var slabs: Array = []                # {at, lean, t, life, tall, wide, n}
var planted := {}                    # id -> {f, grip, at, hit}
var wall_: Array = []                # {at, body, hurt, n}
var dome := {}                       # the raised hill
var steer := {}                      # the Beam's own rift
var _spent := {}


func release_look() -> Dictionary:
	return {"chunks": [SOIL[0], SOIL[1], RIME[0]], "sparks": [RIME[0], RIME[1]], "light": RIME[1], "n": 18}


func busy() -> bool:
	return age < 0.4 or not rifts.is_empty() or not slabs.is_empty() or not planted.is_empty() or not wall_.is_empty() or not dome.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func bolt() -> void:
	throw_body("earth", budget * float(cfg.rock_k), _landed, _rock)
	cue("rock_roll", ev.tip)


## He stamps, and three short cracks run out before him.
func burst() -> void:
	for s in 3:
		_rift(feet_point() + flat_aim() * 0.7, flat_aim().rotated(UP, deg_to_rad(float(cfg.fan_deg)) * (s - 1)), spec.radius_m * float(cfg.burst_far_k))
	cue("ground_crack", feet_point())


## The crack goes where he looks, for as long as he holds it: it can be jumped, and it can be outrun.
func beam() -> void:
	super()
	steer = _rift(feet_point() + flat_aim() * 0.8, flat_aim(), 99.0)
	steer.mps = float(cfg.steer_mps)
	cue("ground_crack", ev.tip)


func nova() -> void:
	var n := int(cfg.nova_n)
	for i in n:
		_rift(feet_point() + flat_aim().rotated(UP, TAU * i / n) * 0.6, flat_aim().rotated(UP, TAU * i / n), spec.radius_m * 0.85)
	# (between two cracks there is room to stand: the frost comes up under whoever is in reach as well)
	for q: Array in near(feet_point() + UP * 0.4, spec.radius_m):
		var f: Fighter = q[0]
		_rift(feet_point() + (f.torso.global_position - feet_point()).slide(UP).normalized() * 0.6, f.torso.global_position - feet_point(), spec.radius_m)
	cue("ground_crack", feet_point())


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		home.scar.mark(spot, spec.radius_m * 0.8, "frost")
		cue("chunk_rise", spot)


## A rampart of ground pushed up on edge. Its foot freezes the boots of whoever leans on it.
func wall() -> void:
	lasting = true
	var way := flat_aim()
	var feet := row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	for foot: Vector3 in feet:
		var tall := float(cfg.wall_tall_m) * (0.82 + 0.18 * sin(wall_.size() * 2.1 + 1.0))
		var b := StaticBody3D.new()
		b.collision_layer = VoxelPart.LAYER_WORLD
		b.collision_mask = 0
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0 * spec.radius_m * float(cfg.wall_k) / maxi(1, feet.size() - 1), tall, 0.4)
		cs.shape = box
		b.add_child(cs)
		add_child(b)
		b.global_transform = Transform3D(Basis(way.cross(UP).normalized(), UP, -way).orthonormalized(), foot + UP * tall * 0.5)
		wall_.append({"at": foot, "tall": tall, "body": b, "hurt": 0.0, "n": wall_.size(), "way": way})
		splash(foot, UP, 8, 3.0, 0.15, SOIL)
	cue("ground_crack", spot_ahead())


## A hill of ice under the ground: it swells, the turf splits, and it bursts.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		dome = {"at": spot, "t": 0.0}
		cue("ground_crack", spot)


## He plants himself. While it holds, no push moves him, and the ground answers whoever strikes him.
func imbue() -> void:
	set_coat(func(h: HitEvent, _part: VoxelPart) -> void:
		_still(source)
		if age - float(told.get("shed", -1.0)) < 0.5:
			return
		coat = maxf(0.01, coat - spec.duration_s * 0.5)
		note("shed", age)
		cue("ground_crack", feet_point())
		_rift(feet_point() + (-h.velocity).slide(UP).normalized() * 0.7, -h.velocity, spec.radius_m * float(cfg.coat_far_k)))
	cue("chunk_rise", feet_point())


# ------------------------------------------------------------------------------------------------ the crack

func _landed(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var way := p.vel.slide(UP).normalized() if p.vel.slide(UP).length() > 0.3 else flat_aim()
	var at: Vector3 = hit.at
	splash(at, hit.get("normal", -way), 18, 3.4, 0.14, SOIL + [RIME[0]])
	cue("rock_knock", at)
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f != null and home.can_hit(f):
		note("struck", f)
		pay_off(f, way, float(cfg.recoil_mps), {"kind": "plaster", "colors": SOIL, "fill": 0.1, "size": 0.07, "climb_s": 0.05, "burn_s": 0.1, "linger_s": 2.0, "top": 0.5}, "earth")
	var foot := ground(at - way * 0.3)
	if foot.is_finite():
		cue("ground_crack", foot)
		_rift(foot - way * 0.3, way, float(cfg.run_m))


func _rift(from: Vector3, dir: Vector3, far: float) -> Dictionary:
	var d := dir.slide(UP).normalized()
	var r := {"at": from, "dir": d if d.length() > 0.5 else flat_aim(), "left": far, "laid": 0.3, "mps": float(cfg.rift_mps), "n": rifts.size() + slabs.size()}
	rifts.append(r)
	return r


func work(dt: float) -> void:
	var jet := stream(dt)
	if not steer.is_empty():
		if jet.is_empty():
			steer.left = 0.0
			steer = {}
		else:
			var want := ((jet.to as Vector3) - (steer.at as Vector3)).slide(UP)
			if want.length() > 0.2:
				steer.dir = (steer.dir as Vector3).slerp(want.normalized(), minf(1.0, float(cfg.steer_k) * dt)).normalized() if (steer.dir as Vector3).dot(want.normalized()) > -0.95 else want.normalized()
	for r: Dictionary in rifts:
		_run(r, dt)
	rifts = rifts.filter(func(r): return float(r.left) > 0.0)
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		cue("ground_crack", at)
		_plant(f, UP * 0.6 + flat_aim(), 1.0)
		for i in 5:
			var d := flat_aim().rotated(UP, TAU * i / 5.0)
			_heave(at + d * spec.radius_m * 0.7, d, 1.1)
	for s: Dictionary in slabs:
		s.t = float(s.t) + dt
	slabs = slabs.filter(func(s): return float(s.t) < float(s.life) and not (retired and float(s.t) > 0.6))
	for id: int in planted.keys():
		_keep(id)
	_rampart()
	if not dome.is_empty():
		_swell(dt)
	if coat > 0.0:
		_still(source)


func _run(r: Dictionary, dt: float) -> void:
	var go := minf(float(r.mps) * dt, float(r.left))
	r.left = float(r.left) - go
	r.laid = float(r.laid) + go
	var next: Vector3 = (r.at as Vector3) + (r.dir as Vector3) * go
	if float(r.laid) >= float(cfg.slab_m):
		r.laid = 0.0
		r.n = int(r.n) + 1
		var foot := ground(next + UP * 0.4, 0.9)
		if not foot.is_finite() or not sees((r.at as Vector3) + UP * 0.35, foot + UP * 0.35):
			r.left = 0.0
			note("stopped", next)
			return
		next = foot
		var side := (r.dir as Vector3).cross(UP) * (1.0 if int(r.n) % 2 == 0 else -1.0)
		_heave(foot + side * 0.16, (side + (r.dir as Vector3) * 0.5).normalized(), 0.85 + 0.35 * rnd(int(r.n), 4))
		if int(r.n) % 4 == 0:
			home.play("chunk_rise", foot, int(r.n))
	r.at = next
	for f: Fighter in others():
		if not _spent.has(f.get_instance_id()) and flat_gap(f, next) < float(cfg.reach_m) and not f.in_air() and absf(ground(f.torso.global_position).y - next.y) < 0.6:
			_plant(f, r.dir, 1.0)


func _heave(at: Vector3, lean: Vector3, k: float) -> void:
	if slabs.size() < int(cfg.slabs_max):
		slabs.append({"at": at, "lean": lean, "t": 0.0, "life": float(cfg.slab_s) * (0.8 + 0.4 * rnd(slabs.size(), 2)), "tall": float(cfg.slab_tall_m) * k, "n": slabs.size() + cast_id})
		splash(at, UP, 4, 2.6, 0.12, SOIL)
		home.scar.mark(at, 0.34, "frost")


# ------------------------------------------------------------------------------------------------ his boots

func _plant(f: Fighter, way: Vector3, k: float) -> void:
	var id := f.get_instance_id()
	_spent[id] = true
	var limb := leg(f)
	if warded(f, way, limb.global_position, "earth"):
		return
	blow(f, limb, limb.global_position - way.slide(UP).normalized() * limb.half_ext.z, way + UP * 0.6, budget * float(cfg.heave_k) * k, "earth", "blunt")
	if not told.has("paid_off"):
		pay_off(f, way.slide(UP) + UP * 0.3, float(cfg.jolt_mps), {"kind": "plaster", "colors": SOIL, "fill": 0.12, "size": 0.07, "climb_s": 0.05, "burn_s": 0.1, "linger_s": 2.0, "top": 0.35}, "earth")
	if DuelDodge.passing(f):
		note("jumped", f)
		return
	var foot := ground(f.torso.global_position)
	if not foot.is_finite():
		return
	var g := hold(f, foot, float(cfg.plant_s), {"colors": SOIL + [RIME[0]], "mound_m": 0.34})
	for i in 4:
		var d := Vector3(cos(TAU * i / 4.0 + 0.5), 0, sin(TAU * i / 4.0 + 0.5))
		_heave(foot + d * 0.42, -d, 0.8)
	if g == null:
		note("too_soon", f)
		return
	planted[id] = {"f": f, "grip": g, "at": foot, "hit": false}
	if planted.size() == 1 and not court.hits.landed.is_connected(_twisted):
		court.hits.landed.connect(_twisted)
	note("planted", f)
	cue("ice_grow", foot)
	if f is Creature:
		f.stagger = maxf(f.stagger, float(cfg.plant_s) * home.room.dazes(f))
	g.ended.connect(func(_why: String): _tear(id))


## No blow moves a planted man: his body gives, his boots do not, and the bone between them pays for it once.
func _twisted(h: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	var p: Dictionary = planted.get(f.get_instance_id(), {})
	if p.is_empty() or p.hit or h.get_meta(&"pair", "") == "earth+ice" or h.kind == "burn":
		return
	p.hit = true
	note("twisted", f)
	(func():
		var limb := leg(f)
		eats(blow(f, limb, limb.global_position, h.velocity.normalized(), budget * float(cfg.twist_k), "earth", "blunt"), float(cfg.twist_m))
		cue("ice_crack", limb.global_position)).call_deferred()


func _keep(id: int) -> void:
	var p: Dictionary = planted[id]
	if not is_instance_valid(p.f) or not p.f.alive:
		planted.erase(id)
		return
	_still(p.f)


## His stand holds against a push: he leans with it and comes back.
func _still(f: Fighter) -> void:
	if not is_instance_valid(f) or not is_instance_valid(f.torso) or f is Creature:
		return
	if Knockback.current != null and is_instance_valid(Knockback.current):      # (his boots are in the ground: he cannot be felled either)
		var id := f.get_instance_id()
		Knockback.current.guard[id] = maxf(float(Knockback.current.guard.get(id, -1.0)), Knockback.current.clock + 0.05)
	f.keep_feet_t = maxf(f.keep_feet_t, 0.05)
	var v := f.torso.linear_velocity.slide(UP)
	if f.state == "stand" and v.length() > 0.6 and (f != source or f.last_move.is_zero_approx()):
		f.reel_t = minf(f.reel_t, 0.05)
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.severed and not part.freeze:
				part.apply_central_impulse(-v * float(cfg.root_k) * part.mass)


## The ground lets go of him, and some of it goes along.
func _tear(id: int) -> void:
	var p: Dictionary = planted.get(id, {})
	planted.erase(id)
	if p.is_empty() or not is_instance_valid(p.f) or not p.f.alive:
		return
	note("tore_free", p.f)
	cue("rock_knock", p.at)
	splash(p.at, UP, 22, 3.2, 0.15, SOIL + [RIME[1]])
	home.scar.mark(p.at, 0.75, "soil")
	var shins := RuneTrap.shins_of(p.f)
	freeze(p.f, shins if not shins.is_empty() else [leg(p.f)], float(cfg.clods_s), (leg(p.f)).global_position)
	p.f.slow(float(cfg.clods_s), float(cfg.clods_slow))


# ------------------------------------------------------------------------------------------------ rampart and hill

func _rampart() -> void:
	if wall_.is_empty():
		return
	if retired or age > spec.duration_s:
		for s: Dictionary in wall_:
			_fall_down(s)
		wall_.clear()
		return
	for f: Fighter in others():
		if _spent.has(f.get_instance_id()):
			continue
		for s: Dictionary in wall_:
			if age > 0.15 and flat_gap(f, s.at) < float(cfg.wall_near_m):
				var off := (f.torso.global_position - (s.at as Vector3)).slide(UP).normalized()
				_plant(f, off, 1.0)
				break


func _fall_down(s: Dictionary) -> void:
	s.body.queue_free()
	for i in 12:
		fling((s.at as Vector3) + UP * float(s.tall) * i / 12.0, Vector3(rnd(i, 1) - 0.5, 0.6, rnd(i, 2) - 0.5) * 2.0, 0.2, SOIL[i % 4] if i % 4 else RIME[0], 0.0, 1.6)


func _swell(dt: float) -> void:
	dome.t = float(dome.t) + dt
	if float(dome.t) < float(cfg.dome_s) and not retired:
		if fposmod(float(dome.t), 0.35) < dt:
			home.play("ice_crack", dome.at, int(float(dome.t) * 10.0))
		return
	var at: Vector3 = dome.at
	dome = {}
	note("burst", at)
	cue("ground_crack", at)
	cue("rock_knock", at)
	splash(at + UP * 0.6, UP, 44, 6.0, 0.2, SOIL + [RIME[0], RIME[1]])
	home.scar.mark(at, 1.0, "soil")
	for i in 7:
		var d := flat_aim().rotated(UP, TAU * i / 7.0)
		_heave(at + d * 0.7, d, 1.4)
		_rift(at + d * 0.8, d, float(cfg.dome_far_m))
	for q: Array in near(at + UP * 0.5, float(cfg.dome_m)):
		var f: Fighter = q[0]
		var way := (f.torso.global_position - at).slide(UP).normalized()
		if not warded(f, way, q[2].global_position, "earth"):
			blow(f, q[2], (q[2] as VoxelPart).global_position - way * 0.2, way + UP * 0.5, budget * 0.6, "earth", "blunt")
			pay_off(f, way + UP * 0.4, float(cfg.recoil_mps) * 1.3, {"kind": "plaster", "colors": SOIL, "fill": 0.16, "size": 0.08, "climb_s": 0.05, "burn_s": 0.1, "linger_s": 2.0, "top": 0.8}, "earth")


# ------------------------------------------------------------------------------------------------ counters

func flame(at: Vector3, r: float) -> void:
	melt(at, r)
	for id: int in planted.keys():
		if (planted[id].at as Vector3).distance_to(at) < r + 0.8:
			note("thawed", planted[id].f)
			planted[id].grip.release("burnt")
	for q: Dictionary in rifts:
		if (q.at as Vector3).distance_to(at) < r + 0.4:
			q.left = 0.0
			note("stopped", at)
	for s: Dictionary in slabs:
		if (s.at as Vector3).distance_to(at) < r:
			s.life = minf(float(s.life), float(s.t) + 0.3)


func felt(school: String, at: Vector3, r: float, energy: float, _from: Vector3) -> void:
	if school == "ice":
		return
	for s: Dictionary in wall_.duplicate():
		if (s.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r * 0.45:
			s.hurt = float(s.hurt) + energy
			splash(at, -(s.way as Vector3), 6, 2.4, 0.13, SOIL)
			if float(s.hurt) > float(cfg.wall_J):
				_fall_down(s)
				wall_.erase(s)
			return
	if not dome.is_empty() and energy > 8.0 and at.distance_to(dome.at) < r + 0.6:
		dome.t = float(cfg.dome_s)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if not dome.is_empty() and near_flat(dome.at, at, float(cfg.dome_m)):
		return dome.at
	for r: Dictionary in rifts:       # (a crack that comes his way)
		if ((at - (r.at as Vector3)).slide(UP)).dot(r.dir) > 0.0 and Geometry3D.get_closest_point_to_segment(at, r.at, (r.at as Vector3) + (r.dir as Vector3) * minf(3.0, float(r.left))).slide(UP).distance_to(at.slide(UP)) < 0.6:
			return at - (r.dir as Vector3).cross(UP) * 0.3
	return Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

## A square rock with its corners knocked off, frost in every crack.
func _rock(t: float, _v: float) -> Array:
	var out := []
	var s := by_size("rock_m") * 0.5
	var turn := Basis(Vector3(1, 0.3, 0).normalized(), t * 7.0)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				if absi(x) + absi(y) + absi(z) == 3 and (x + y * 2 + z * 3) % 2 == 0:
					continue
				var id := x * 9 + y * 3 + z + 13
				out.append(VoxelShape.cube(turn * (Vector3(x, y, z) * s * 0.72), s * 0.78, RIME[id % 3] if id % 4 == 0 else SOIL[id % 4], 0.0, 1.0, 0.8 if id % 4 == 0 else 0.0))
	return out


## A slab stands up out of the crack, leaning away from it, white along its broken edge.
func _slab(out: Array, at: Vector3, lean: Vector3, tall: float, up: float, n: int, wide := 3) -> void:
	var axis := (UP * 1.5 + lean).normalized()
	var side := axis.cross(lean).normalized() if absf(axis.dot(lean)) < 0.98 else Vector3.RIGHT
	var rows := maxi(2, int(tall / 0.17))
	for x in wide:
		var high := rows - (n + x) % 2
		for y in high:
			var edge := y == high - 1 or (n + x * 3 + y) % 7 == 0
			out.append(VoxelShape.cube(at + side * (x - (wide - 1) * 0.5) * 0.17 + axis * (0.17 * y - tall * (1.0 - up)), 0.185, RIME[(x + y) % 3] if edge else SOIL[(x * 2 + y + n) % 4], 0.0, 1.0, 0.8 if edge else 0.0))


func paint(out: Array) -> void:
	for s: Dictionary in slabs:
		var u := minf(1.0, float(s.t) * 11.0) * clampf((float(s.life) - float(s.t)) * 2.5, 0.0, 1.0)
		_slab(out, s.at, s.lean, float(s.tall), u, int(s.n))
	for r: Dictionary in rifts:        # (its head: the ground jumps)
		for i in 5:
			out.append(VoxelShape.cube((r.at as Vector3) + (r.dir as Vector3) * 0.12 * i + UP * (0.16 - 0.03 * i) * absf(sin(age * 30.0 + i)), 0.2 - 0.02 * i, SOIL[i % 4], 0.0))
	for s: Dictionary in wall_:
		var u := clampf(age * 7.0 - 0.3 * absf(int(s.n) - wall_.size() * 0.5), 0.0, 1.0)
		var side := (s.way as Vector3).cross(UP)
		for j in 2:
			_slab(out, (s.at as Vector3) + side * (j - 0.5) * 0.4 + (s.way as Vector3) * 0.1 * (1 if (j + int(s.n)) % 2 else -1), (s.way as Vector3) * (0.3 if (j + int(s.n)) % 2 else -0.3), float(s.tall) * (1.05 - 0.15 * j), u, int(s.n) * 2 + j, 3)
	if not dome.is_empty():
		var u := clampf(float(dome.t) / float(cfg.dome_s), 0.0, 1.0)
		var r := float(cfg.dome_m) * 0.62
		for i in 90:
			var a := i * 2.39996
			var d := sqrt((i + 0.5) / 90.0)
			var high := sqrt(maxf(0.0, 1.0 - d * d)) * 0.95 * u
			var split := absf(sin(a * 2.5)) < 0.16 + 0.3 * u and u > 0.3
			out.append(VoxelShape.cube((dome.at as Vector3) + Vector3(cos(a) * d * r, high - 0.1 + (0.02 * sin(age * 50.0 + i) if u > 0.75 else 0.0), sin(a) * d * r), 0.24, RIME[i % 3] if split else SOIL[i % 4], 0.0, 1.0, 1.0 if split else 0.0))
	if not trap.is_empty():
		for i in 6:
			var d := flat_aim().rotated(UP, TAU * i / 6.0)
			for j in 5:
				out.append(VoxelShape.cube((trap.at as Vector3) + d * float(trap.r) * (0.2 + 0.17 * j) + d.cross(UP) * 0.05 * sin(j * 2.0 + i) + UP * -0.02, 0.12, RIME[(i + j) % 3], 0.0, 1.0, 0.8))
	if coat > 0.0:
		var c := feet_point()
		for i in 6:
			var d := flat_aim().rotated(UP, TAU * i / 6.0 + 0.3)
			_slab(out, c + d * 0.42, d * -0.5, 0.5, clampf(age * 6.0, 0.0, 1.0), i)
