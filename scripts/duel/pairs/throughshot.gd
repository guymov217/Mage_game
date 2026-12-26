extends "res://scripts/duel/pairs/pair_forms.gd"
## Telekinesis then Air. One hard object and one straight line. Air
## bursts at contact only. Shards fly on through the first body; close
## stone can return them to the same person's exposed back.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Hail := preload("res://scripts/duel/pairs/hailstone.gd")
const Quarry := preload("res://scripts/duel/pairs/quarry.gd")
const RIM := Color("a0ffe1")
const FLASH := Color("effff4")
const STONE := [Color("5d5a72"), Color("898daa"), Color("cebca6")]
const WOOD := [Color("743c22"), Color("bb7941"), Color("ffbd71")]
var chips := []
var pops := []
var rack := []
var _ammo := []
var _pelted := {}
var _next := 0.0
var _fed := 0


func release_look() -> Dictionary:
	return {"chunks": STONE, "sparks": [RIM, FLASH], "shape": "block", "light": Hand.MAIN, "n": 14}


func busy() -> bool:
	return not pops.is_empty() or not chips.is_empty() or not rack.is_empty()


## A spent rock has priority. Otherwise snap one nearby splinter or
## take a pebble from the slab underfoot, never through another wall.
func _load_object() -> Array:
	for c: Variant in home.casts:
		if not is_instance_valid(c) or not (c is Hail or c is Quarry or c.has_method(&"take_cleaver_back")) or c.retired or c.is_queued_for_deletion():
			continue
		for s: Dictionary in c.laid:
			if ev.tip.distance_to(s.at) < float(cfg.ammo_m) and sees(ev.tip, s.at + UP * 0.12):
				if c.has_method(&"take_cleaver_back"):
					if not c.take_cleaver_back(s):
						continue
				else:
					c.laid.erase(s)
				note("reused", s.at)
				return STONE
	var best := float(cfg.ammo_m)
	var plank: Breakable
	var at := ev.tip
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.kind != "wood" or b.pid in _ammo or not b.is_inside_tree() or b.get_world_3d() != get_world_3d():
			continue
		var mid := Growth.box_of(b).get_center()
		var d := ev.tip.distance_to(mid)
		if d > best:
			continue
		var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(ev.tip, mid, MASK))
		if hit.is_empty() or SolidPieces.breakable_of(hit.collider) != b:
			continue
		at = hit.position
		plank = b
		best = d
	if plank != null:
		_ammo.append(plank.pid)
		plank.struck(at, Breakable.J_MIN, at.direction_to(ev.tip))
		note("splinter", at)
		return WOOD
	var here := feet_point()
	var floor_ := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(here + UP * 0.18, here - UP * 0.25, MASK))
	if not floor_.is_empty():
		var tile := SolidPieces.breakable_of(floor_.collider)
		if tile != null and tile.node in court.ids("floor") and tile.pid not in _ammo:
			tile.struck(here, Breakable.J_MIN, UP)
			_ammo.append(tile.pid)
			note("pebble", here)
	return STONE


func _fire(from: Vector3, way: Vector3, n: int, colors: Array) -> void:
	var p := throw_body("telekinesis", budget * float(cfg.throw_k) / n, _contact.bind(colors), _flying.bind(colors), from, way)
	if p != null:
		p.can_sever = false
		p.kind = "blunt"
		cue("hand_out", from)


func bolt() -> void:
	_fire(ev.tip, ev.aim_dir, 1, _load_object())


func burst() -> void:
	for i in range(-1, 2):
		_fire(ev.tip, ev.aim_dir.rotated(UP, i * deg_to_rad(float(cfg.fan_deg))), 3, _load_object())


func nova() -> void:
	var from := source.torso.global_position
	var all := near(from, float(cfg.nova_m))
	all.sort_custom(func(a, b): return a[1] < b[1])
	for i in 3:
		var way := flat_aim().rotated(UP, TAU * i / 3.0)
		if i < all.size():
			way = from.direction_to(all[i][2].global_position)
		_fire(from + way * 0.32, way, 3, _load_object())


func beam() -> void:
	super()


func wall() -> void:
	lasting = true
	for foot: Vector3 in row(int(cfg.wall_n), 1.88):
		rack.append({"at": foot + UP * 0.92, "colors": _load_object()})


func raise() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		lasting = true
		for i in 3:
			rack.append({"at": spot + UP * (0.55 + 0.43 * i), "colors": _load_object()})
		_next = float(cfg.arm_s)


func rune() -> void:
	var spot := spot_ahead()
	if spot.is_finite():
		set_trap(spot, spec.radius_m)
		trap["colors"] = _load_object()


func imbue() -> void:
	var colors := _load_object()
	set_coat(func(h: HitEvent, part: VoxelPart) -> void:
		coat = 0.0
		note("burst_coat")
		var way := -h.velocity.normalized() if not h.velocity.is_zero_approx() else flat_aim()
		var at := part.global_position + way * 0.35
		for entry: Array in near(at, float(cfg.coat_m)):
			if entry[0].slot == h.caster_id or entry[0] is Creature:
				_fire(at, at.direction_to(entry[2].global_position), 1, colors)
				return
		_pop(at, way, null, colors))


func _contact(p: SolidPieces.Piece, hit: Dictionary, colors: Array) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var f: Fighter = hit.get("fighter")
	if f == null or not home.can_hit(f):
		# Even thin cover consumes the whole object on the approach.
		splash(hit.at, hit.normal, 11, 1.9, 0.072, colors)
		note("caught_by_cover")
		return
	_burst(f, hit.part, hit.at, hit.dir, colors)


func _burst(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, colors: Array) -> void:
	if not is_instance_valid(f) or not home.can_hit(f) or warded(f, way, at, "telekinesis"):
		return
	if not struck.has(f.get_instance_id()):
		eats(blow(f, part, at, way, budget * float(cfg.burst_k), "air", "blunt"), float(cfg.bruise_m))
		var shove := way.slide(UP).normalized()
		pay_off(f, flat_aim() if shove.is_zero_approx() else shove, float(cfg.recoil_mps),
			{"kind": "plaster", "colors": [RIM, FLASH], "fill": 0.16, "size": 0.075, "climb_s": 0.06, "burn_s": 0.08, "linger_s": 0.22}, "air")
	_pop(at, way, f, colors)


func _skip(f: Fighter) -> Array[RID]:
	var out: Array[RID] = []
	for body: Fighter in [source, f]:
		if not is_instance_valid(body):
			continue
		for part: VoxelPart in body.parts:
			if is_instance_valid(part):
				out.append(part.get_rid())
	return out


func _pop(at: Vector3, way: Vector3, f: Fighter, colors: Array) -> void:
	var axis := way.normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	pops.append({"frame": Hand.facing(at, axis), "birth": age})
	var side := axis.cross(UP).normalized() if absf(axis.y) < 0.9 else Vector3.RIGHT
	var up := side.cross(axis).normalized()
	var skip := _skip(f)
	for i in int(cfg.chip_n):
		var a := TAU * i / float(cfg.chip_n - 1)
		var dir := axis if i == 0 else (axis + (side * cos(a) + up * sin(a)) * tan(deg_to_rad(float(cfg.spread_deg)))).normalized()
		chips.append({"at": at, "dir": dir, "dist": 0.0, "back": false, "ignore": skip, "first": f, "color": colors[i % colors.size()]})
	cue("rock_knock", at)
	note("broke", at)


## Every chip sweeps its own path, from the same side of the first
## body as the hit. Never skip a wall behind it. A rebound can come
## back only once, and never through the original Ward.
func _fly(s: Dictionary, dt: float) -> bool:
	var stop: Vector3 = s.at + s.dir * float(cfg.chip_mps) * dt
	var ray := PhysicsRayQueryParameters3D.create(s.at, stop, SolidPieces.mask(), s.ignore)
	ray.hit_from_inside = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		s.at = stop
		s.dist += float(cfg.chip_mps) * dt
		return float(s.dist) < float(cfg.chip_far_m)
	var part := hit.collider as VoxelPart
	if part != null:
		var f := part.fighter as Fighter
		if not is_instance_valid(f) or not home.can_hit(f) or part.severed or part.missing or DuelDodge.passing(f):
			return false
		var id := f.get_instance_id()
		if not _pelted.has(id) and not warded(f, s.dir, hit.position, "earth"):
			_pelted[id] = true
			eats(blow(f, part, hit.position, s.dir, budget * float(cfg.chip_k), "earth", "blunt"), float(cfg.part_m))
			note("in_back" if s.back and s.first == f else "behind", f)
		return false
	var rock := SolidPieces.breakable_of(hit.collider)
	if s.back or float(s.dist) > float(cfg.back_m) or rock == null or rock.kind not in ["marble", "stone", "slate"]:
		return false
	var n: Vector3 = hit.normal
	if n.is_zero_approx() or n.dot(s.dir) > -0.6:
		return false
	s.at = hit.position + n * 0.024
	s.dir = (s.dir as Vector3).bounce(n)
	s.ignore = _skip(null)
	s.back = true
	note("rebound", s.at)
	return true


func work(dt: float) -> void:
	var jet := stream(dt)
	if not jet.is_empty() and age >= _next and _fed < 4:
		_fed += 1
		_next = age + float(cfg.beat_s)
		_fire(jet.from, jet.dir, 4, _load_object())
	if retired or age >= spec.duration_s:
		rack.clear()
	if spec.form == "raise" and not rack.is_empty() and age >= _next:
		_next = age + float(cfg.beat_s)
		var top: Dictionary = rack.pop_back()
		var targets := near(top.at, float(cfg.reach_m))
		var way := flat_aim()
		if not targets.is_empty():
			way = (top.at as Vector3).direction_to(targets[0][2].global_position)
		_fire(top.at, way, 3, top.colors)
	if spec.form == "wall" and age >= float(cfg.arm_s):
		for s: Dictionary in rack.duplicate():
			for entry: Array in near(s.at, float(cfg.wall_m)):
				if struck.has(entry[0].get_instance_id()):
					continue
				_burst(entry[0], entry[2], entry[2].global_position, flat_aim(), s.colors)
				rack.erase(s)
				break
	if not trap.is_empty():
		var f := sprung()
		if f != null:
			var part := leg(f)
			if part != null and sees(trap.at + UP * 0.12, part.global_position):
				_burst(f, part, part.global_position, UP, trap.colors)
				trap = {}
	pops = pops.filter(func(s): return age - float(s.birth) < 0.27)
	for s: Dictionary in chips.duplicate():
		if not _fly(s, dt):
			chips.erase(s)


func arcane(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.state = SolidPieces.GONE
			splash(p.pos, UP, 6, 1.5, 0.08, STONE)
			note("dispelled")
	for s: Dictionary in rack.duplicate():
		if at.distance_to(s.at) <= r:
			rack.erase(s)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap = {}


func _object(out: Array, frame: Transform3D, colors: Array) -> void:
	Hand.far_cubes(out, frame, 0.52, 0.68)
	for i in range(-4, 5):
		for j in range(-1, 2):
			var at := Vector3(i * 0.104, -0.14 + 0.085 * j, -0.04 + sin(i * 1.5) * 0.026)
			out.append(VoxelShape.cube(frame * at, 0.118, colors[absi(i + j) % 3], 0.0))
			if i in [-3, 3]:
				out.append(VoxelShape.cube(frame * (at - Vector3.BACK * 0.067), 0.08, RIM, 0.95))


func _flying(t: float, _speed: float, colors: Array) -> Array:
	var out := []
	_object(out, Transform3D(Basis(Vector3.FORWARD, t * 6.0), Vector3.ZERO), colors)
	return out


func paint(out: Array) -> void:
	for s: Dictionary in rack:
		_object(out, Hand.facing(s.at, flat_aim()), s.colors)
	if not trap.is_empty():
		_object(out, Hand.facing(trap.at + UP * 0.1, UP), trap.colors)
	if coat > 0.0:
		_object(out, Hand.facing(source.torso.global_position + UP * 0.45 + flat_aim().cross(UP) * 0.5, flat_aim()), STONE)
	for s: Dictionary in pops:
		var u := (age - float(s.birth)) / 0.27
		var radius := 0.1 + 0.62 * sin(u * PI * 0.5)
		for i in 34:
			var a := TAU * i / 34.0
			var at: Vector3 = s.frame * Vector3(cos(a) * radius, sin(a) * radius, 0.0)
			out.append(VoxelShape.cube(at, 0.135 * (1.0 - u), FLASH if i % 3 == 0 else RIM, 1.55))
	for s: Dictionary in chips:
		for i in 5:
			out.append(VoxelShape.cube(s.at - s.dir * i * 0.077, 0.108 - i * 0.017, s.color if i == 0 else RIM, 0.57))
