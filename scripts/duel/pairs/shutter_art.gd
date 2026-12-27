extends RefCounted
## Purple knuckles hide thin gold slits, then fan apart. A small rising
## mark stays over someone revealed after the flash itself has gone.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const RIM := Color("ecbeff")
const SUN := Color("fffbde")
const HONEY := Color("ffc244")
const INK := Color("341349")
const KNUCKLE := [INK, Hand.DEEP, Hand.MAIN, RIM]


static func print_style() -> Dictionary:
	return {"kind": "plaster", "colors": KNUCKLE, "cold": [RIM, HONEY], "emit": 0.24,
		"size": 0.057, "fill": 0.115, "climb_s": 0.21, "burn_s": 0.24, "linger_s": 0.39,
		"top": 0.77, "run_m": 0.09, "sheen": 0.46}


static func _closed(out: Array, at: Vector3, way: Vector3, size: float, pulse: float) -> void:
	var t := Hand.facing(at + UP * 0.078 * size, way)
	Hand.far_cubes(out, t, 0.58 * size, 0.91)
	for j in range(-1, 2):
		var x := 0.127 * j
		for k in 5:
			var p := Vector3(x, 0.011 + 0.069 * k, -0.22 + 0.017 * k * k)
			out.append(VoxelShape.cube(t * (p * size), (0.036 + 0.008 * pulse) * size, SUN if k == 2 else HONEY, 0.71 + pulse * 0.23))
	out.append(VoxelShape.cube(at, 0.144 * size, HONEY, 0.88))


static func flight(_t: float, _speed: float) -> Array:
	var out := []
	_closed(out, Vector3.ZERO, Vector3.FORWARD, 0.84, 0.55)
	return out


static func _open(out: Array, at: Vector3, way: Vector3, u: float, calm: bool) -> void:
	var scale_ := (0.69 if calm else 1.0) * (1.0 - u * u)
	Hand.far_cubes(out, Hand.facing(at + UP * 0.16, way), 0.69 * scale_, 0.05)
	out.append(VoxelShape.cube(at, 0.29 * scale_, SUN, 1.17))
	var side := way.cross(UP)
	for n in 8:
		var axis := side.rotated(way, n * PI * 0.25)
		for j in (4 if n % 2 else 7):
			var dist := 0.13 + 0.083 * j + (0.0 if calm else 0.29 * u)
			var p := at + axis * dist + way * (0.012 * j)
			out.append(VoxelShape.cube(p, (0.138 - j * 0.014) * scale_, HONEY if j > 3 else SUN, 0.85))


static func _post(out: Array, at: Vector3) -> void:
	for j in 11:
		var rise := j * 0.143
		var p := at - UP * (1.52 - rise)
		var width := 0.16 + (0.16 if j in [0, 1, 9, 10] else 0.0)
		out.append(VoxelShape.cube(p, width, INK if j % 3 else Hand.DEEP, 0.13))
		for i in 3:
			var axis := Vector3.LEFT.rotated(UP, TAU * i / 3.0 + j * 0.45)
			out.append(VoxelShape.cube(p + axis * width * 0.65, 0.071, HONEY if j in [1, 9] else RIM, 0.6))


static func _floor(out: Array, at: Vector3, way: Vector3) -> void:
	var side := way.cross(UP)
	for j in 5:
		var start := at - UP * 0.168 + side * (j - 2) * 0.29
		for k in (9 - absi(j - 2) * 2):
			var p := start + way * (0.18 * k - 0.4) + side * (j - 2) * 0.025 * k
			var gold := k == 3 or k == 8 - absi(j - 2) * 2
			out.append(VoxelShape.cube(p, 0.178, HONEY if gold else Hand.DEEP, 0.71 if gold else 0.17))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var way: Vector3 = c.flat_aim()
	var pulse := 0.5 if calm else 0.5 + 0.5 * sin(6.1 * float(c.age))
	for e: Dictionary in c.palms:
		if c.spec.form == "raise":
			_post(out, e.at)
		elif c.spec.form == "rune":
			_floor(out, e.at, way)
		if e.get("dim", false):
			Hand.far_cubes(out, Hand.facing(e.at, way), 0.44, 0.06)
			out.append(VoxelShape.cube(e.at + UP * 0.11, 0.17, INK, 0.0))
			continue
		_closed(out, e.at, way, 0.79 if c.spec.form == "wall" else 1.07, pulse)
	for e: Dictionary in c.stars:
		_open(out, e.at, way, clampf(float(c.age - e.born) / 0.32, 0.0, 1.0), calm)
	for e: Dictionary in c.marked.values():
		if not is_instance_valid(e.f) or not is_instance_valid(e.f.torso):
			continue
		var base: Vector3 = e.f.torso.global_position + UP * (0.92 + 0.034 * pulse)
		for k in range(-2, 3):
			out.append(VoxelShape.cube(base + UP * absi(k) * 0.072 + way.cross(UP) * k * 0.078, 0.082, HONEY if k else SUN, 0.58))
	if not c.jet.is_empty() and not c.palms.is_empty():
		var at: Vector3 = c.palms[0].at
		var steps := clampi(ceili(c.jet.from.distance_to(at) * 6.6), 4, 118)
		for j in steps:
			var p: Vector3 = c.jet.from.lerp(at, float(j) / steps)
			out.append(VoxelShape.cube(p, 0.072, RIM if j % 4 == 3 else Hand.MAIN, 0.51))
	if c.coat > 0.0 and is_instance_valid(c.casting_arm()):
		_closed(out, c.casting_arm().global_position, way, 0.48, pulse)
