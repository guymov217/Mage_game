extends "res://scripts/duel/pairs/pair_cast.gd"
## Sound then Ice: SPLINTER. A front of sound rolls over the floor and lays a crust of ice on all it crosses: stone, wood,
## men. One beat later the note comes back and the crust bursts, nearest first, in a running line of splinters.
## So the blow has two halves, and between them there is time: fire on the crust, or a step out of the frosted lane, saves
## the second one. Ice that already stood in the lane breaks too. Air breaks the front up; a facing Ward stops it.
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const MINT := [Color("7af7d4"), Color("3fd6b4"), Color("c9fff0")]
var fronts: Array = []               # {at, dir, half, reach, r, k, seen, dead}
var crust: Array = []                # {at, t, due, size, seed}      on the floor
var coats: Array = []                # {f, due, t, k}                on a man
var props: Array = []                # {b, at, due}
var shards: Array = []               # {at, vel, t, size, c}
var slabs: Array = []                # the wall: {at, tall, t, body, hum}
var bell := {}
var trap := {}
var armour := 0.0
var hold_t := -1.0
var _tick := 0.0
var _spent := {}
var _pins := {}
var vox: VoxelShape


func start() -> void:
	if DisplayServer.get_name() != "headless":
		vox = VoxelShape.new()
		vox.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(vox)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Ice.ICE[2], MINT[2], Ice.ICE[0]], "sparks": [MINT[0], MINT[1]], "shape": "shard", "light": MINT[0], "n": 20}


func _front(at: Vector3, dir: Vector3, half_deg: float, reach: float, k: float) -> void:
	fronts.append({"at": at, "dir": dir, "half": deg_to_rad(half_deg), "reach": reach, "r": 0.5, "k": k, "seen": {}, "laid": 0.5})
	cue("splinter_hum", at + dir * 0.6)


func bolt() -> void:
	_front(feet_point(), flat_aim(), float(cfg.lane_deg), by_size("reach_m"), 1.0)


func burst() -> void:
	var spot := ground(ev.tip + ev.aim_dir * minf(ev.tip.distance_to(ev.lock_point), by_size("reach_m") * 0.6) + UP * 0.3)
	if spot.is_finite():
		_front(spot, flat_aim(), 180.0, spec.radius_m * float(cfg.boom_k), 1.0)


func beam() -> void:
	hold_t = 0.0


func nova() -> void:
	_front(feet_point(), flat_aim(), 180.0, spec.radius_m * float(cfg.nova_k), 1.0)


func rune() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		trap = {"at": spot, "r": spec.radius_m, "arm": age + float(cfg.arm_s)}
		cue("ice_grow", spot)


func wall() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if not spot.is_finite():
		return
	lasting = true
	var way := flat_aim()
	var side := way.cross(UP).normalized()
	var n := int(cfg.wall_n)
	for i in n:
		var foot := ground(spot + side * lerpf(-1.0, 1.0, float(i) / (n - 1)) * spec.radius_m * float(cfg.wall_k))
		if foot.is_finite():
			slabs.append(_reed(foot, way, float(cfg.wall_tall_m) * (0.82 + 0.18 * sin(i * 1.3)), 0.04 * i))
	cue("ice_grow", spot)


func raise() -> void:
	var spot := ground(ev.lock_point + UP * 0.2)
	if spot.is_finite():
		lasting = true
		bell = {"at": spot, "next": age + 0.7, "left": int(cfg.rings), "swing": 0.0}
		cue("ice_grow", spot)


func imbue() -> void:
	armour = spec.duration_s
	court.hits.landed.connect(_struck)
	cue("ice_grow", source.torso.global_position)


func _struck(h: HitEvent, f: Fighter, _part: VoxelPart, _res: Dictionary) -> void:
	if armour > 0.0 and f == source and h.caster_id != source.slot:
		armour = 0.0
		note("rung")
		_front(feet_point(), flat_aim(), 180.0, float(cfg.coat_reach_m), 1.0)


# ------------------------------------------------------------------------------------------------ the front

func _in_arc(w: Dictionary, p: Vector3, wide := 0.0) -> bool:
	var d := (p - (w.at as Vector3)).slide(UP)
	return d.length() < 0.4 or (w.dir as Vector3).angle_to(d) <= float(w.half) + wide / maxf(0.5, d.length())


func _roll(w: Dictionary, dt: float) -> void:
	w.r = float(w.r) + float(cfg.front_mps) * dt
	# The floor takes its crust in rows as the front passes.
	while float(w.laid) < minf(float(w.r), float(w.reach)):
		w.laid = float(w.laid) + float(cfg.row_m)
		var r: float = w.laid
		var arc := minf(float(w.half), PI)
		var n := clampi(roundi(2.0 * arc * r / float(cfg.row_m)), 1, 26)
		for i in n:
			if crust.size() >= int(cfg.crust_max):
				break
			var a := lerpf(-arc, arc, (i + 0.5) / n) + 0.09 * sin(r * 9.0 + i * 3.3)
			var foot := ground((w.at as Vector3) + (w.dir as Vector3).rotated(UP, a) * r, 0.9)
			if foot.is_finite():
				crust.append({"at": foot, "t": 0.0, "due": float(cfg.pulse_s), "size": 0.8 + 0.5 * Ice.rnd(i, int(r * 10.0)), "seed": i + int(r * 7.0)})
	for f: Fighter in others():
		var id := f.get_instance_id()
		var body := f.torso.global_position
		if w.seen.has(id) or not _in_arc(w, body, 0.35):
			continue
		var d := (body - (w.at as Vector3)).slide(UP)
		if f is Creature:
			d = d.limit_length(flat_gap(f, w.at))     # (the note meets the near side of a great beast, not its middle)
		if d.length() > float(w.r) + 0.2 or (absf(body.y - (w.at as Vector3).y) > float(cfg.tall_m) and not _up_to(f)):
			continue
		w.seen[id] = true
		var way := d.normalized() if d.length() > 0.1 else w.dir as Vector3
		if warded(f, way, body, "sound"):
			continue
		# The hit: a blunt push on the side that faces the wave. It bends round corners at half power.
		var k := float(w.k) * (1.0 if sees((w.at as Vector3) + UP * 0.9, body) else 0.5)
		_blow(f, f.torso, body - way * f.torso.half_ext.z, way, budget * k * float(cfg.front_k), "sound", "blunt")
		if not coats.any(func(c): return c.f == f):
			coats.append({"f": f, "t": 0.0, "due": float(cfg.pulse_s), "k": k})
			note("crusted", f)
			home.play("ice_grow", body, cast_id)
			if RuneTrap.claim_control(f, float(cfg.pulse_s)):
				f.slow(float(cfg.pulse_s), float(cfg.crust_slow))
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or w.seen.has(b.get_instance_id()):
			continue
		var c := Growth.box_of(b).get_center()
		var flat := (c - (w.at as Vector3)).slide(UP).length()
		if flat > float(w.r) or flat > float(w.reach) or absf(c.y - (w.at as Vector3).y) > float(cfg.tall_m) or not _in_arc(w, c):
			continue
		w.seen[b.get_instance_id()] = true
		if props.size() < int(cfg.props_max) and (b.kind in ["ice", "glass", "crystal"] or props.size() < int(cfg.props_max) / 2):
			props.append({"b": b, "at": c, "due": float(cfg.pulse_s), "way": (c - (w.at as Vector3)).slide(UP).normalized()})
	# Ice another pair left standing in the lane.
	for c in home._alive():
		if c != self:
			for p: Vector3 in c.ice_points():
				if _in_arc(w, p) and p.distance_to(w.at) < float(w.r):
					c.shatter(p, 0.3)
					_spray(p, UP, 7)
					note("broke_ice", p)


## Sound needs no floor: a tall beast, or one that hangs over the lane, hears the note too, and the crust leaps up to it.
func _up_to(f: Fighter) -> bool:
	if not f is Creature:
		return false
	var air := afloat(f)
	if not air.is_empty():
		for k in 5:
			_spray((air.under as Vector3).lerp(air.low, k / 5.0), UP, 3)
	return air.is_empty() or float(air.high) <= float(Tuning.value("pairs.afloat").top_m)


func _blow(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, J: float, school: String, kind: String) -> void:
	var id := f.get_instance_id()
	J = minf(J, budget - float(_spent.get(id, 0.0)))
	if J > 0.05 and is_instance_valid(part):
		_spent[id] = float(_spent.get(id, 0.0)) + J
		var strike_ev := strike(f, part, at, way, J, school, kind)
		if school == "ice" and is_instance_valid(strike_ev):
			var teeth: Array = _pins.get(id, [])
			if teeth.size() >= 3 or part.get_instance_id() in teeth:
				return
			teeth.append(part.get_instance_id())
			_pins[id] = teeth
			var proud: Dictionary = SolidPieces.r("lodge.proud_max_m")
			var length := minf(0.17, 0.04 + float(proud.get(SolidPieces.part_group(String(part.part_name)), 0.13)))
			court.solid.after_strike(strike_ev, part, {"mat":"ice_shard", "school":"ice", "form":spec.form,
				"cast":cast_id, "caster":source, "size_m":length, "thick_m":length * 0.31,
				"mass_kg":minf(strike_ev.mass_kg, 0.061), "cubes":_tooth(length)})


## Recessed tip on -Z, pale split tails and an exposed mint seam on +Z.
static func _tooth(length: float) -> Array:
	var cells := []
	for i in 5:
		var edge := length * (0.135 + 0.043 * i)
		var at := Vector3.BACK * length * (-0.43 + 0.173 * i)
		cells.append(VoxelShape.cube(at, edge, Ice.ICE[i % 4], 0.22, 1.0, 0.91))
		if i >= 2:
			cells.append(VoxelShape.cube(at + Vector3.RIGHT * (edge * 0.41), edge * 0.43, Ice.CORE, 0.68, 1.0, 0.85))
	for side in [-1.0, 1.0]:
		var at := Vector3(0.088 * float(side), 0.0, 0.39) * length
		cells.append(VoxelShape.cube(at, length * 0.17, MINT[2] if side > 0 else MINT[1], 0.48, 1.0, 0.86))
	return cells


## The note comes back. The crust on him bursts off three parts at once and every splinter leaves a hole.
func _burst_coat(c: Dictionary) -> void:
	var f: Fighter = c.f
	if not is_instance_valid(f) or not f.alive:
		return
	var parts := f.parts.filter(func(p): return is_instance_valid(p) and not p.severed and not p.missing)
	var n := mini(3, parts.size())
	for i in n:
		var part: VoxelPart = parts[(cast_id + i * 3) % parts.size()]
		var out := (part.global_position - f.torso.global_position).slide(UP)
		out = out.normalized() if out.length() > 0.05 else Vector3(cos(i * 2.1), 0, sin(i * 2.1))
		ClothLayer.frost(f, part, part.global_position + out * part.half_ext.x, 0.8)
		_blow(f, part, part.global_position + out * part.half_ext.x, -out, budget * float(c.k) * (1.0 - float(cfg.front_k)) / n, "ice", "stab")
		_spray(part.global_position, out, 9, 0.46)
	note("splintered", f)
	# The crust has broken. A fine rime leaves the actual teeth visible.
	var rime := {"kind":"plaster", "colors":[Ice.ICE[2], Ice.CORE, MINT[0]], "fill":0.26, "size":0.032, "sheen":0.83,
		"climb_s":0.08, "burn_s":0.2, "linger_s":3.5, "top":1.0}
	pay_off(f, (f.torso.global_position - source.torso.global_position).slide(UP).normalized() + UP * 0.1, float(cfg.recoil_mps) * sqrt(clampf(float(c.k), 0.2, 1.0)), rime, "ice")
	cue("splinter_burst", f.torso.global_position)


func _spray(at: Vector3, way: Vector3, n: int, scale_k := 1.0) -> void:
	for i in n:
		if shards.size() >= int(cfg.shards_max):
			return
		var a := i * 2.4 + at.x * 5.0
		var v := (way * 1.6 + Vector3(cos(a), 0.9 + 0.8 * Ice.rnd(i, 3), sin(a))).normalized() * lerpf(2.5, 6.5, Ice.rnd(i, cast_id % 9))
		shards.append({"at": at, "vel": v, "t": 0.0, "size": (0.11 + 0.10 * Ice.rnd(i, 5)) * scale_k, "c": i})


func step(dt: float) -> void:
	for w: Dictionary in fronts:
		_roll(w, dt)
	fronts = fronts.filter(func(w): return float(w.r) < float(w.reach))
	for q: Dictionary in crust:
		q.t = float(q.t) + dt
		if float(q.t) >= float(q.due):
			_spray((q.at as Vector3) + UP * 0.08, UP, 2)
			if int(q.seed) % 6 == 0:
				home.scar.mark(q.at, 0.2, "frost")
			if not told.has("pulse"):
				note("pulse")
				cue("splinter_burst", q.at)
	crust = crust.filter(func(q): return float(q.t) < float(q.due))
	for c: Dictionary in coats.duplicate():
		c.t = float(c.t) + dt
		if is_instance_valid(c.f) and home.soaked(c.f.torso.global_position):
			c.due = minf(float(c.due), 0.05 + float(c.t))   # (wet cloth freezes through: it goes at once)
		if float(c.t) >= float(c.due):
			coats.erase(c)
			_burst_coat(c)
	for q: Dictionary in props.duplicate():
		q.due = float(q.due) - dt
		if float(q.due) <= 0.0:
			props.erase(q)
			if is_instance_valid(q.b) and not q.b.broken:
				var frail: bool = q.b.kind in ["ice", "glass", "crystal"]
				q.b.struck(q.at, budget * (4.0 if frail else 0.5), q.way)
				_spray(q.at, UP, 6)
	for s: Dictionary in shards:
		s.t = float(s.t) + dt
		s.vel += Vector3.DOWN * 9.8 * dt
		s.at += (s.vel as Vector3) * dt
	shards = shards.filter(func(s): return float(s.t) < 0.9)
	armour = maxf(0.0, armour - dt) if source.alive else 0.0
	if hold_t >= 0.0:
		hold_t += dt
		_tick -= dt
		if hold_t > spec.duration_s or (ev.held_fn.is_valid() and not bool(ev.held_fn.call())) or not source.alive:
			hold_t = -1.0
		elif _tick <= 0.0:
			_tick = float(cfg.beam_every_s)
			var hand := ev.caster.tip()
			var aim: Vector3 = ((ev.aim_fn.call() as Vector3) - hand).slide(UP).normalized() if ev.aim_fn.is_valid() else flat_aim()
			_front(feet_point(), aim, float(cfg.cone_deg), by_size("reach_m") * 0.6, _tick / spec.duration_s)
	if not trap.is_empty():
		_wait_trap()
	if not slabs.is_empty():
		_hum(dt)
	if not bell.is_empty():
		_toll(dt)


func _wait_trap() -> void:
	if age > spec.duration_s or retired:
		trap = {}
		return
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if not f.in_air() and flat_gap(f, trap.at) <= float(trap.r):
			var at: Vector3 = trap.at
			trap = {}
			note("sprung", f)
			_front(at, flat_aim(), 180.0, spec.radius_m * float(cfg.boom_k), 1.0)
			return


func _reed(at: Vector3, way: Vector3, tall: float, wait: float) -> Dictionary:
	var b := StaticBody3D.new()
	b.collision_layer = VoxelPart.LAYER_WORLD
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, tall, 0.24)
	cs.shape = box
	b.add_child(cs)
	add_child(b)
	b.global_transform = Transform3D(Basis(way.cross(UP).normalized(), UP, -way).orthonormalized(), at + UP * tall * 0.5)
	b.set_meta(&"pair_ice", true)
	return {"at": at, "tall": tall, "t": -wait, "body": b, "hum": 0.0}


## Organ pipes of ice. What touches or strikes one rings it, and that pipe goes off in his face.
func _hum(dt: float) -> void:
	for s: Dictionary in slabs.duplicate():
		s.t = float(s.t) + dt
		if age > spec.duration_s or retired:
			_drop_slab(s)
			continue
		if float(s.t) < 0.3:
			continue
		var hit := false
		for f: Fighter in others():
			if flat_gap(f, s.at) < float(cfg.wall_near_m):
				hit = true
		for p: SolidPieces.Piece in court.solid.live():
			if p.caster != source and p.in_flight() and (p.pos - (s.at as Vector3)).slide(UP).length() < 0.5 and p.pos.y < (s.at as Vector3).y + float(s.tall):
				hit = true
				p.vel *= 0.25
				note("caught", p.pos)
		if hit:
			var at: Vector3 = s.at
			_drop_slab(s)
			note("rung", at)
			_front(at, flat_aim(), 180.0, float(cfg.pipe_reach_m), 1.0 / 3.0)
			return


func _drop_slab(s: Dictionary) -> void:
	slabs.erase(s)
	if is_instance_valid(s.body):
		s.body.queue_free()
	for i in 4:
		_spray((s.at as Vector3) + UP * float(s.tall) * 0.25 * i, UP, 3)


func _toll(dt: float) -> void:
	bell.swing = maxf(0.0, float(bell.swing) - dt)
	if age > spec.duration_s or retired or int(bell.left) <= 0:
		_spray((bell.at as Vector3) + UP * 1.2, UP, 24)
		cue("splinter_burst", bell.at)
		bell = {}
		return
	if age >= float(bell.next):
		bell.next = age + float(cfg.ring_every_s)
		bell.left = int(bell.left) - 1
		bell.swing = 0.8
		note("tolled", bell.left)
		_front(bell.at, flat_aim(), 180.0, by_size("bell_reach_m"), 1.0 / float(cfg.rings))


# ------------------------------------------------------------------------------------------------ counters

func ice_points() -> Array:
	return slabs.map(func(s): return s.at + UP * float(s.tall) * 0.6) + crust.slice(0, 6).map(func(q): return q.at)


func flame(at: Vector3, r: float) -> void:
	var n := crust.size() + coats.size() + slabs.size()
	crust = crust.filter(func(q): return (q.at as Vector3).distance_to(at) > r + 0.5)
	coats = coats.filter(func(c): return is_instance_valid(c.f) and c.f.torso.global_position.distance_to(at) > r + 0.9)
	for s: Dictionary in slabs.duplicate():
		if ((s.at as Vector3) + UP * 0.8).distance_to(at) < r + 0.8:
			_drop_slab(s)
	if not bell.is_empty() and ((bell.at as Vector3) + UP * 1.2).distance_to(at) < r + 0.8:
		bell = {}
	if crust.size() + coats.size() + slabs.size() < n:
		note("melted", at)
		cue("steam_hiss", at)


## Wind in the lane tears the front apart where it stands.
func gust(at: Vector3, r: float) -> void:
	var n := fronts.size()
	fronts = fronts.filter(func(w): return absf((at - (w.at as Vector3)).slide(UP).length() - float(w.r)) > r + 1.5 or not _in_arc(w, at, 1.0))
	if fronts.size() < n:
		note("scattered", at)


func over() -> bool:
	return age > 0.3 and fronts.is_empty() and crust.is_empty() and coats.is_empty() and props.is_empty() and shards.is_empty() and slabs.is_empty() \
		and bell.is_empty() and trap.is_empty() and armour <= 0.0 and hold_t < 0.0


# ------------------------------------------------------------------------------------------------ the look

func _process(_dt: float) -> void:
	if vox == null:
		return
	var out := []
	for w: Dictionary in fronts:
		_draw_front(out, w)
	for q: Dictionary in crust:
		_draw_crust(out, q)
	for c: Dictionary in coats:
		_draw_coat(out, c.f, clampf(float(c.t) * 9.0, 0.0, 1.0), clampf(float(c.t) / float(c.due), 0.0, 1.0))
	for s: Dictionary in shards:
		var k := 1.0 - pow(float(s.t) / 0.9, 3.0)
		var d := (s.vel as Vector3).normalized()
		for j in 3:
			out.append(VoxelShape.cube((s.at as Vector3) - d * float(s.size) * 0.7 * j, float(s.size) * (1.0 - 0.28 * j) * k, Ice.CORE if j == 0 else Ice.ICE[int(s.c) % 4], 0.8 - 0.25 * j, 1.0, 0.6))
	for s: Dictionary in slabs:
		_draw_pipe(out, s)
	if not bell.is_empty():
		_draw_bell(out)
	if not trap.is_empty():
		_draw_trap(out)
	if armour > 0.0:
		_draw_coat(out, source, clampf(age * 4.0, 0.0, 1.0), 0.35 + 0.2 * sin(age * 9.0))
	vox.set_cubes(Ice.clear_eye(out, get_viewport().get_camera_3d()))


## Three solid crests one behind the other, knee high at the sides and chest high in the middle, stepping in time.
func _draw_front(out: Array, w: Dictionary) -> void:
	var arc := minf(float(w.half), PI)
	for c in 3:
		var r := float(w.r) - 0.42 * c
		if r < 0.35:
			continue
		var n := clampi(roundi(2.0 * arc * r / 0.17), 3, 110)
		for i in n:
			var u := (i + 0.5) / n
			var a := lerpf(-arc, arc, u)
			var brow := 1.0 if arc > 2.0 else sin(u * PI)
			var tall := (0.28 + 0.85 * brow) * (1.0 - 0.25 * c) * (0.8 + 0.2 * sin(i * 1.1 - age * 30.0))
			var foot := (w.at as Vector3) + (w.dir as Vector3).rotated(UP, a) * r
			var rows := 2 if n > 70 else 4
			for y in rows:
				var v := float(y) / (rows - 1)
				var lean := (w.dir as Vector3).rotated(UP, a) * 0.16 * v
				out.append(VoxelShape.cube(foot + lean + UP * (0.08 + tall * v), 0.15 - 0.03 * c, MINT[(c + y) % 3] if y < rows - 1 else Ice.CORE, 0.9 - 0.25 * c))


## A plate and its needles. In its last moments it trembles and whitens.
func _draw_crust(out: Array, q: Dictionary) -> void:
	var grow := clampf(float(q.t) * 9.0, 0.0, 1.0)
	var near := clampf(float(q.t) / float(q.due), 0.0, 1.0)
	var shake := 0.03 * near * near * sin(age * 90.0 + float(q.seed))
	var s := 0.17 * float(q.size) * grow
	for i in 5:
		var a := TAU * i / 5.0 + float(q.seed)
		var tall := (0.10 + 0.20 * Ice.rnd(int(q.seed), i)) * grow
		var p := (q.at as Vector3) + Vector3(cos(a) * s * 1.1 + shake, 0.02, sin(a) * s * 1.1)
		var c: Color = (Ice.ICE[(i + int(q.seed)) % 4] as Color).lerp(Ice.CORE, near * 0.8)
		out.append(VoxelShape.cube(p, s, c, 0.05 + 0.5 * near * near, 1.0, 0.9))
		if i < 3:
			out.append(VoxelShape.cube(p + UP * tall * 0.6, s * 0.6, c, 0.1 + 0.6 * near, 1.0, 0.9))
			out.append(VoxelShape.cube(p + UP * tall, s * 0.36, Ice.CORE, 0.15 + 0.6 * near, 1.0, 0.9))


func _draw_coat(out: Array, f: Fighter, grow: float, near: float) -> void:
	if not is_instance_valid(f):
		return
	var n := 0
	for p: VoxelPart in f.parts:
		n += 1
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var t := p.global_transform.orthonormalized()
		for i in 9:
			var a := TAU * i / 9.0 + n
			var y := lerpf(-0.85, 0.85, Ice.rnd(n, i))
			var d := Vector3(cos(a), 0, sin(a))
			var c := t * (Vector3(d.x * p.half_ext.x, y * p.half_ext.y, d.z * p.half_ext.z) + d * 0.05)
			var spike := t.basis * d
			var s := 0.11 * grow
			var tint: Color = (Ice.ICE[(i + n) % 4] as Color).lerp(Ice.CORE, near * 0.8)
			out.append(VoxelShape.cube(c + spike * 0.02 * sin(age * 80.0 + i) * near, s, tint, 0.08 + 0.6 * near * near, 1.0, 0.9))
			if i % 3 == 0:
				out.append(VoxelShape.cube(c + spike * 0.10, s * 0.65, Ice.CORE, 0.15 + 0.6 * near, 1.0, 0.9))
				out.append(VoxelShape.cube(c + spike * 0.17, s * 0.4, MINT[2], 0.3 + 0.6 * near, 1.0, 0.9))


func _draw_pipe(out: Array, s: Dictionary) -> void:
	var up := clampf(float(s.t) * 4.0, 0.0, 1.0)
	var rows := int(float(s.tall) / 0.14)
	for y in rows:
		if float(y) / rows > up:
			return
		var ring := maxf(0.0, sin(age * 6.0 - y * 0.8 + (s.at as Vector3).z * 3.0))
		for k in 6:
			if y in [rows / 3, rows / 3 + 1] and k == 1:
				continue          # (the mouth of the pipe)
			var a := TAU * k / 6.0
			out.append(VoxelShape.cube((s.at as Vector3) + Vector3(cos(a) * (0.15 + 0.02 * ring), 0.07 + 0.14 * y, sin(a) * (0.15 + 0.02 * ring)), 0.135, Ice.ICE[(k + y) % 4] if y % 5 else MINT[1], 0.2 + 0.7 * ring * float(y % 5 == 0), 1.0, 0.95))


func _draw_bell(out: Array) -> void:
	var at: Vector3 = bell.at
	var up := clampf(age * 2.5, 0.0, 1.0)
	for x in [-1.0, 1.0]:
		for y in int(14 * up):
			out.append(VoxelShape.cube(at + flat_aim().cross(UP) * x * 0.62 + UP * (0.07 + 0.14 * y), 0.13, Ice.ICE[(y + int(x)) % 4], 0.15, 1.0, 0.95))
	for i in int(10 * up):
		out.append(VoxelShape.cube(at + flat_aim().cross(UP) * (-0.62 + 0.138 * i) + UP * 1.98, 0.14, Ice.ICE[i % 4], 0.15, 1.0, 0.95))
	var tilt := sin(age * 11.0) * 0.5 * float(bell.swing)
	var t := Transform3D(Basis(flat_aim().cross(UP).normalized(), tilt), at + UP * 1.9)
	for y in 8:
		var r: float = [0.12, 0.2, 0.24, 0.26, 0.28, 0.31, 0.36, 0.42][y] * up
		var n := maxi(6, int(TAU * r / 0.12))
		for i in n:
			var a := TAU * i / n
			out.append(VoxelShape.cube(t * Vector3(cos(a) * r, -0.12 - 0.11 * y, sin(a) * r), 0.13, Ice.ICE[(i + y) % 4] if y != 6 else MINT[1], 0.2 + 1.4 * float(bell.swing), 1.0, 0.95))
	for j in 4:
		out.append(VoxelShape.cube(t * Vector3(0, -0.6 - 0.12 * j, 0.2 * sin(age * 11.0 + 1.0) * float(bell.swing)), 0.10 + 0.03 * float(j == 3), Ice.CORE, 0.9))


## The waiting trap: a frozen tuning fork laid in three ripples of ice.
func _draw_trap(out: Array) -> void:
	var at: Vector3 = trap.at
	var up := clampf(age * 2.5, 0.0, 1.0)
	for c in 3:
		var r := float(trap.r) * (0.42 + 0.28 * c) * up
		var n := int(TAU * r / 0.15)
		for i in n:
			var a := TAU * i / n
			if fposmod(a + c * 0.7 + 0.2, TAU / 3.0) < 0.38:
				continue
			var wave := maxf(0.0, sin(age * 3.4 - c * 1.2))
			out.append(VoxelShape.cube(at + Vector3(cos(a) * r, 0.03 + 0.07 * wave, sin(a) * r), 0.14 - 0.02 * c, Ice.ICE[i % 4] if i % 4 else MINT[0], 0.25 + 0.8 * wave, 1.0, 0.9))
	for x in [-1.0, 1.0]:
		for j in 5:
			out.append(VoxelShape.cube(at + Vector3(x * 0.13 * up, 0.03, -0.02 - 0.11 * j), 0.11, Ice.CORE, 0.8 + 0.4 * sin(age * 25.0)))
	for j in 5:
		out.append(VoxelShape.cube(at + Vector3(0, 0.03, 0.1 + 0.11 * j), 0.11, Ice.CORE, 0.8))


## Where a bot at `at` would be caught (see UniquePairs.hazard).
func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if not bell.is_empty() and near_flat(bell.at, at, by_size("bell_reach_m")):
		return bell.at
	for s: Dictionary in slabs:
		if near_flat(s.at, at, float(cfg.wall_near_m)):
			return s.at
	return Vector3.INF
