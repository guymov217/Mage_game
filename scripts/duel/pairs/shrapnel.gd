extends "res://scripts/duel/pairs/pair_forms.gd"
## Earth then Air: SHRAPNEL. A rock with wind shut up in it. It does not have to hit: beside him it stops in the air, hangs there whistling
## while the cracks open, and goes off as a star of its own gravel, every stone flying straight out. A Ward held to the front does not help
## against what comes from over the shoulder; a pillar between does. Every wall and body in reach keeps the marks.
const ROCK := [Color("8a7a68"), Color("6d5f50"), Color("a39380"), Color("544a40")]
const DUST := [Color("d9cbb4"), Color("c4b498")]
var hung: Array = []                 # {at, t, wait, r, k, n, turn}
var shots: Array = []                # {from, dir, far, t, n}: gravel in the air, a picture of rays already cast
var pillars: Array = []              # the Wall: {at, body, hurt, tall, n}
var tower := {}
var _flying: Array = []
var _hits := {}                      # id -> stones that have found him
var _tick := 0.0


func release_look() -> Dictionary:
	return {"chunks": [ROCK[0], ROCK[1], ROCK[2]], "sparks": [DUST[0]], "light": DUST[0], "n": 16}


func busy() -> bool:
	return age < 0.4 or not hung.is_empty() or not shots.is_empty() or not pillars.is_empty() or not tower.is_empty()


# ------------------------------------------------------------------------------------------------ forms

func _throw(from: Vector3, dir: Vector3, k: float) -> void:
	var p := throw_body("earth", budget * float(cfg.rock_k) * k, _meets.bind(k), _rock.bind(sqrt(k)), from, dir)
	if p != null:
		p.set_meta(&"k", k)
		_flying.append(p)


func bolt() -> void:
	_throw(ev.tip, ev.aim_dir, 1.0)
	cue("rock_roll", ev.tip)


func burst() -> void:
	_hang(source.torso.global_position + flat_aim() * float(cfg.burst_m) + UP * 0.3, spec.radius_m, 1.0, 0.12)


func beam() -> void:
	super()


func nova() -> void:
	var c := source.torso.global_position
	var n := int(cfg.nova_n)
	for i in n:
		var d := flat_aim().rotated(UP, TAU * (i + 0.5) / n)
		if sees(c, c + d * spec.radius_m * 0.55):
			_hang(c + d * spec.radius_m * 0.55 + UP * 0.35, spec.radius_m * 0.7, 0.8, float(cfg.hang_s) * 0.6)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		cue("chunk_rise", spot)


## A wall of stone with the wind shut up in it. Whoever breaks a block of it gets the block in his face.
func wall() -> void:
	lasting = true
	var way := flat_aim()
	var feet := row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k))
	for foot: Vector3 in feet:
		var tall := float(cfg.wall_tall_m) * (0.85 + 0.15 * sin(pillars.size() * 2.3))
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
		pillars.append({"at": foot, "tall": tall, "body": b, "hurt": 0.0, "n": pillars.size(), "way": way, "wide": box.size.x})
	cue("chunk_rise", spot_ahead())


## A pillar that keeps throwing stones up off its top: each bursts over the ring round it.
func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		tower = {"at": spot, "next": 0.7, "left": int(cfg.tower_n)}
		cue("chunk_rise", spot)


func imbue() -> void:
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("shed", age)
		var way := (-h.velocity).slide(UP).normalized()
		_hang(part.global_position + way * 0.7, float(cfg.star_m), 0.9, 0.08))
	cue("chunk_rise", source.torso.global_position)


# ------------------------------------------------------------------------------------------------ it stops, and goes off

func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	var f: Fighter = hit.get("fighter")
	cue("rock_knock", hit.at)
	if p.ward_hit:
		note("ward")
	elif f != null and home.can_hit(f):
		note("struck", f)
	var at := (hit.at as Vector3) + (hit.get("normal", UP) as Vector3) * 0.3
	# The swept rock can graze the side of cover before it reaches shoulder
	# level. The fuse still whistles for its full time on OUR side of the wall.
	if f == null and not p.ward_hit and not hit.get("floor", false):
		for other: Fighter in others():
			var skin := skin_at(other, at)
			if skin.distance_to(at) < float(cfg.near_m) and not sees(at, skin):
				_air_burst(at, k, other)
				return
	_hang(at, float(cfg.star_m), k, float(cfg.hang_s) * 0.35)


func _air_burst(at: Vector3, k: float, f: Fighter) -> void:
	_hang(at, float(cfg.star_m), k, float(cfg.hang_s))
	note("air_burst", f)


func _hang(at: Vector3, r: float, k: float, wait: float) -> void:
	hung.append({"at": at, "t": 0.0, "wait": wait, "r": r, "k": k, "n": hung.size() + int(age * 10.0)})
	note("hangs", at)
	home.play("stone_whistle", at, hung.size() + cast_id)


func work(dt: float) -> void:
	var jet := stream(dt)
	_tick -= dt
	if not jet.is_empty() and _tick <= 0.0:
		_tick = float(cfg.beam_every_s)
		_throw(jet.from, jet.dir, float(cfg.beam_k))
		home.play("rock_roll", jet.from, int(age * 10.0))
	# It does not need to hit him: when it is level with him it stops.
	for p: SolidPieces.Piece in _flying:
		if not p.in_flight():
			continue
		for f: Fighter in others():
			var d := skin_at(f, p.pos) - p.pos
			var ahead := d.dot(p.vel.normalized())
			if d.length() < float(cfg.near_m) and ahead < float(cfg.level_m):
				p.state = SolidPieces.GONE
				_air_burst(p.pos + UP * 0.25, float(p.get_meta(&"k", 1.0)), f)
				break
	_flying = _flying.filter(func(p): return p.in_flight())
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap = {}
		splash(at, UP, 16, 3.6, 0.13, ROCK)
		cue("chunk_rise", at)
		# (it jumps out of the floor to the height of his chest, a step to the side)
		_hang(at + flat_aim().cross(UP) * 0.6 + UP * 1.1, float(cfg.star_m), 1.0, float(cfg.hang_s) * 0.7)
	for h: Dictionary in hung.duplicate():
		h.t = float(h.t) + dt
		if float(h.t) >= float(h.wait):
			hung.erase(h)
			_star(h.at, float(h.r), float(h.k))
	for s: Dictionary in shots:
		s.t = float(s.t) + dt
	shots = shots.filter(func(s): return float(s.t) * float(cfg.stone_mps) < float(s.far) + 1.2)
	if not tower.is_empty():
		_spit()
	if not pillars.is_empty() and age >= float(cfg.arm_s) and not retired and age <= spec.duration_s:
		_press_wall()
	if not pillars.is_empty() and (retired or age > spec.duration_s):
		for w: Dictionary in pillars:
			w.body.queue_free()
			for i in 8:
				fling((w.at as Vector3) + UP * float(w.tall) * i / 8.0, Vector3(rnd(i, 1) - 0.5, 0.5, rnd(i, 2) - 0.5) * 1.6, 0.2, ROCK[i % 4], 0.0, 1.5)
		pillars.clear()


## Pressing against a charged block cracks its face, just as a blow can
## break it. Only the touched block bursts, on the side that was pressed.
func _press_wall() -> void:
	for f: Fighter in others():
		if DuelDodge.passing(f) or struck.has(f.get_instance_id()):
			continue
		for w: Dictionary in pillars:
			var body: StaticBody3D = w.body
			var mid := body.global_position
			var skin := skin_at(f, mid)
			var d := body.to_local(skin).abs()
			if d.x > float(w.wide) * 0.5 or d.y > float(w.tall) * 0.5 + 0.15 or d.z > 0.2 + float(cfg.level_m) + 0.15:
				continue
			var way: Vector3 = w.way
			if (f.torso.global_position - mid).dot(way) < 0.0:
				way = -way
			var face := mid + way * 0.21
			var ray := PhysicsRayQueryParameters3D.create(face, skin, MASK)
			ray.exclude = [body.get_rid()]
			if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			body.collision_layer = 0
			body.queue_free()
			pillars.erase(w)
			note("pressed", face)
			_hang(face, float(cfg.star_m), 0.7, float(cfg.hang_s) * 0.35)
			break


## The star: gravel in every direction. What a stone meets first, it marks.
func _star(at: Vector3, r: float, k: float) -> void:
	note("star", at)
	cue("stone_burst", at)
	splash(at, UP, 18, 4.0, 0.12, DUST)
	home.touch("earth", "gravel", at, 6.0, at, self)
	var space := get_world_3d().direct_space_state
	var n := int(cfg.stones)
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var a := i * 2.39996 + float(cast_id % 7)
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at, at + d * r, MASK))
		var far := r
		if not hit.is_empty():
			far = at.distance_to(hit.position)
			if (hit.normal as Vector3).y > 0.6:
				if i % 3 == 0:
					home.scar.mark(hit.position, 0.16 + 0.1 * rnd(i, 1), "soil")
			var thing := SolidPieces.breakable_of(hit.collider)
			if thing != null and not thing.broken:
				thing.struck(hit.position, float(cfg.prop_J), d)
		shots.append({"from": at, "dir": d, "far": far, "t": 0.0, "n": i, "ends": not hit.is_empty()})
	for q: Array in near(at, r):
		_pelt(q[0], at, r, k)
	for p: SolidPieces.Piece in court.solid.live():
		if p.in_flight() and p.caster != source and p.pos.distance_to(at) < r * 0.6 and sees(at, p.pos):
			p.vel = p.vel * 0.35 + (p.pos - at).normalized() * float(cfg.shot_mps)
			note("shot_down", p.pos)


## Many small bites, spread over everything of his that the burst can see, and the shove of the air that drove them.
func _pelt(f: Fighter, at: Vector3, r: float, k: float) -> void:
	var way := (f.torso.global_position - at)
	way = way.normalized() if way.length() > 0.2 else flat_aim()
	if warded(f, way, f.torso.global_position, "earth"):
		return
	var parts: Array = f.parts.filter(func(p): return is_instance_valid(p) and not p.severed and not p.missing and p.global_position.distance_to(at) < r * 1.2 and sees(at, p.global_position))
	if f is Creature:                      # (its parts are bigger than the star: the one that is nearest takes it)
		parts = [brushes(f, at, 99.0)]
	if parts.is_empty() or parts[0] == null:
		return
	var far := clampf(1.0 - 0.5 * f.torso.global_position.distance_to(at) / r, 0.4, 1.0) if not f is Creature else 1.0
	var n := int(cfg.bites)
	for i in n:
		var p: VoxelPart = parts[(i * 5 + cast_id) % parts.size()]
		var d := (p.global_position - at).normalized()
		var side := d.cross(UP).normalized() if absf(d.y) < 0.95 else Vector3.RIGHT
		var spot := p.global_position - d * 0.1 + side * (rnd(i, 4) - 0.5) * p.half_ext.x * 1.5 + UP * (rnd(i, 5) - 0.5) * p.half_ext.y * 1.6
		eats(blow(f, p, spot, d, budget * float(cfg.pelt_k) * k * far / n, "earth", "blunt"), float(cfg.bite_m))
	_hits[f.get_instance_id()] = int(_hits.get(f.get_instance_id(), 0)) + n
	note("pelted", f)
	pay_off(f, way.slide(UP) + UP * 0.18, float(cfg.recoil_mps) * sqrt(k * far), {"kind": "plaster", "colors": DUST, "fill": 0.12, "size": 0.05, "climb_s": 0.05, "burn_s": 0.1, "linger_s": 2.0, "top": 1.0}, "earth")
	if f is Creature:
		f.stagger = maxf(f.stagger, float(cfg.daze_s) * home.room.dazes(f))


func _spit() -> void:
	if retired or age > spec.duration_s or int(tower.left) <= 0:
		splash((tower.at as Vector3) + UP * 0.6, UP, 20, 2.8, 0.17, ROCK)
		tower = {}
		return
	if age < float(tower.next):
		return
	tower.next = age + float(cfg.tower_every_s)
	tower.left = int(tower.left) - 1
	var top := (tower.at as Vector3) + UP * float(cfg.tower_m)
	var f := foe()
	var d := (f.torso.global_position - top).slide(UP) if f != null else flat_aim()
	_hang(top + d.limit_length(float(cfg.tower_far_m)) + UP * 0.5, float(cfg.star_m), 0.5, float(cfg.hang_s))
	splash(top, UP, 8, 3.0, 0.12, ROCK)


# ------------------------------------------------------------------------------------------------ counters

## Wind carries a hanging stone off, away from where the wind came.
func gust(at: Vector3, r: float) -> void:
	for h: Dictionary in hung:
		if (h.at as Vector3).distance_to(at) < r + 0.8:
			h.at = (h.at as Vector3) + ((h.at as Vector3) - at).slide(UP).normalized() * float(cfg.drift_m)
			note("blown_off", h.at)


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	for w: Dictionary in pillars.duplicate():
		if (w.at as Vector3).slide(UP).distance_to(at.slide(UP)) < r * 0.3 + float(w.wide) * 0.5:
			w.hurt = float(w.hurt) + energy
			splash(at, -(w.way as Vector3), 5, 2.2, 0.1, ROCK)
			if float(w.hurt) > float(cfg.wall_J):
				w.body.queue_free()
				pillars.erase(w)
				var back := (from - at).slide(UP).normalized() if from.is_finite() and from.distance_to(at) > 0.05 else (w.way as Vector3)
				note("burst_back", at)
				_star((w.at as Vector3) + UP * float(w.tall) * 0.6 + back * 0.5, float(cfg.star_m) * 1.2, 0.7)
			return
	if school != "air" and energy > 4.0:
		for h: Dictionary in hung:
			if (h.at as Vector3).distance_to(at) < r + 0.2:
				h.t = h.wait


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for h: Dictionary in hung:
		if near_flat(h.at, at, float(h.r)):
			return h.at
	return tower.at if not tower.is_empty() and near_flat(tower.at, at, 2.0) else Vector3.INF


# ------------------------------------------------------------------------------------------------ the look

func _rock(t: float, _v: float, k: float) -> Array:
	return _stone(Basis(Vector3(0.4, 1, 0.2).normalized(), t * 9.0), by_size("rock_m") * 0.5 * k, 0.0)


## Eight corners and six faces of a rock. As `open` goes to 1 they stand off from each other and the pale wind shows between.
func _stone(turn: Basis, r: float, open: float) -> Array:
	var out := []
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var id := x * 9 + y * 3 + z + 13
				if x == 0 and y == 0 and z == 0:
					continue
				out.append(VoxelShape.cube(turn * (Vector3(x, y, z) * r * (0.6 + 0.34 * open)), r * 0.66, ROCK[id % 4], 0.0))
	if open > 0.0:
		out.append(VoxelShape.cube(Vector3.ZERO, r * 1.1 * (0.6 + open), DUST[0], 1.3))
	return out


func paint(out: Array) -> void:
	for h: Dictionary in hung:
		var u := clampf(float(h.t) / maxf(0.05, float(h.wait)), 0.0, 1.0)
		var shake := Vector3(sin(age * 70.0), cos(age * 83.0), sin(age * 61.0)) * 0.02 * u
		var turn := Basis(UP, age * (4.0 + 14.0 * u))
		for c: Array in _stone(turn, by_size("rock_m") * 0.5 * sqrt(float(h.k)), u):
			c[0] = (c[0] as Vector3) + (h.at as Vector3) + shake
			out.append(c)
		for i in 6:        # jets of dust out of the cracks
			var a := TAU * i / 6.0 + age * 14.0 * u
			for j in 3:
				out.append(VoxelShape.cube((h.at as Vector3) + Vector3(cos(a), 0.3 * sin(i * 2.0), sin(a)) * (0.3 + 0.16 * j * (0.4 + u)), 0.055, DUST[j % 2], 0.0))
	for s: Dictionary in shots:
		var d := float(s.t) * float(cfg.stone_mps)
		var far := float(s.far)
		var id := int(s.n)
		if d < far:
			out.append(VoxelShape.cube((s.from as Vector3) + (s.dir as Vector3) * d, 0.09 + 0.07 * rnd(id, 1), ROCK[id % 4], 0.0))
		for j in 5:        # (a straight thread of dust behind each)
			var back := d - 0.16 * (j + 1)
			if back > 0.0 and back < far:
				out.append(VoxelShape.cube((s.from as Vector3) + (s.dir as Vector3) * back, 0.06 * (1.0 - j * 0.15), DUST[(id + j) % 2], 0.0))
	for w: Dictionary in pillars:
		var up := clampf(age * 7.0 - 0.3 * absf(int(w.n) - pillars.size() * 0.5), 0.0, 1.0)
		var side := (w.way as Vector3).cross(UP)
		var rows := int(float(w.tall) / 0.24)
		for y in rows:
			for x in 3:
				var id := int(w.n) * 31 + y * 5 + x
				var crack := id % 6 == 0
				out.append(VoxelShape.cube((w.at as Vector3) + side * (x - 1) * float(w.wide) / 3.0 + UP * (0.24 * y + 0.12 - float(w.tall) * (1.0 - up)) + (w.way as Vector3) * 0.05 * (rnd(id, 1) - 0.5), 0.27, DUST[0] if crack else ROCK[id % 4], 1.25 if crack and up >= 1.0 else 0.0))
	if not tower.is_empty():
		var up := clampf(age * 4.0, 0.0, 1.0)
		for i in 60:
			var v := (i + 0.5) / 60.0
			var a := i * 2.39996
			out.append(VoxelShape.cube((tower.at as Vector3) + Vector3(cos(a), 0, sin(a)) * lerpf(0.42, 0.24, v) + UP * v * float(cfg.tower_m) * up, 0.24, ROCK[i % 4], 0.0))
	if not trap.is_empty():
		for i in 5:
			var d := flat_aim().rotated(UP, TAU * i / 5.0)
			for j in 4:
				out.append(VoxelShape.cube((trap.at as Vector3) + d * float(trap.r) * (0.15 + 0.2 * j) + d.cross(UP) * 0.06 * sin(j * 3.0 + i) + UP * -0.01, 0.1, DUST[j % 2] if j % 2 else ROCK[3], 0.0))
	if coat > 0.0:
		var i := 0
		for p: VoxelPart in source.parts:
			i += 1
			if is_instance_valid(p) and not p.severed and not p.missing and p != source.head:
				var tr := p.global_transform.orthonormalized()
				for s in [-1.0, 1.0]:
					out.append(VoxelShape.cube(tr * Vector3(s * p.half_ext.x * 1.15, p.half_ext.y * 0.3 * s, p.half_ext.z * 0.4), 0.17, ROCK[(i + int(s)) % 4], 0.0))
