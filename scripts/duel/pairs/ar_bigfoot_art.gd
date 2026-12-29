extends RefCounted
## A pair of sliding caliper jaws on a brass-toothed rack. The open space
## between them belongs to the actual limb. Never draw a substitute limb.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const WHITE := Color("fffaf0")
const SHADE := Color("a6e2ea")
const TEAL := Color("15dbc2")
const STEEL := Color("125169")
const INK := Color("102e47")
const BRASS := Color("ffb751")


static func release_look() -> Dictionary:
	return {"chunks": [STEEL, TEAL, WHITE, INK], "light": SHADE, "sparks": [BRASS, WHITE],
		"shape": "scale", "n": 15}


static func _bar(out: Array, a: Vector3, b: Vector3, w: float, col: Color, glow := 0.44) -> void:
	var n := clampi(ceili(a.distance_to(b) / w), 1, 56)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), w, col, glow))


static func _rack(out: Array, at: Vector3, x: Vector3, y: Vector3, half: float) -> void:
	_bar(out, at - x * half, at + x * half, 0.048, STEEL, 0.16)
	for i in range(-4, 5):
		var p := at + x * half * i / 4.0
		_bar(out, p, p + y * (0.084 if i % 2 == 0 else 0.048), 0.031, BRASS, 0.66)


static func _jaw(out: Array, root: Vector3, across: Vector3, up: Vector3, k: float, small: bool) -> void:
	var x := across * k
	var y := up * k
	var lo := root - y * 0.122
	var hi := root + y * 0.163
	_bar(out, lo, hi, 0.076 * k, STEEL, 0.18)
	_bar(out, lo - x * 0.049, hi - x * 0.049, 0.052 * k, TEAL, 0.76)
	_bar(out, lo, lo - (x + y * 0.45) * 0.101, 0.066 * k, TEAL)
	out.append(VoxelShape.cube(hi, 0.103 * k, BRASS, 0.56, 1.0, 0.94))
	out.append(VoxelShape.cube(hi - across.cross(up) * 0.061 * k, 0.054 * k, INK, 0.0))
	# Arrow reads in silhouette even when the moving rack has come to rest.
	var peak := root + x * (0.088 if small else 0.173)
	for s: int in [-1, 1]:
		_bar(out, peak, peak + x * (0.085 if small else -0.085) + y * s * 0.083, 0.047 * k, WHITE, 0.91)


static func _gauge(out: Array, at: Vector3, x: Vector3, y: Vector3, gap: float, k: float, small: bool) -> void:
	_rack(out, at + y * 0.163 * k, x, y, gap + k * 0.072)
	for s: int in [-1, 1]:
		_jaw(out, at + x * gap * s, x * s, y, k, small)


static func _palm(out: Array, at: Vector3, way: Vector3, width: float, curl: float) -> void:
	var first := out.size()
	var frame := Basis(way.cross(UP), way, -UP)
	Hand.far_cubes(out, Transform3D(frame, at), width, curl)
	for i in range(first, out.size()):
		var col: Color = out[i][2]
		out[i][2] = BRASS if col == Hand.RIM else (SHADE if col == Hand.DEEP else (TEAL if col == Hand.DARK else WHITE))
		out[i][3] = 0.59 if col != Hand.RIM else 0.96


static func flight(t: float, speed: float, calm: bool, fan := false, small := false) -> Array:
	var out := []
	var u := 0.0 if calm else t
	if fan:
		_palm(out, Vector3.ZERO, Vector3.BACK, 0.36, 0.31 + 0.17 * sin(u * 4.0))
	else:
		for x in range(-2, 3):
			for y in range(-2, 3):
				for z in range(-2, 3):
					var r := x * x + y * y + z * z
					if r > 6 or r < 2:
						continue
					var col := SHADE if y < -1 or z == 2 else WHITE
					out.append(VoxelShape.cube(Vector3(x, y, z) * 0.061, 0.063, col, 0.86))
	var axis := Vector3.RIGHT.rotated(Vector3.FORWARD, 0.19 * sin(4.1 * u))
	_gauge(out, Vector3.BACK * 0.068, axis, axis.cross(Vector3.FORWARD), 0.232, 0.75, small)
	for s: int in [-1, 1]:
		for i in 9:
			var f := i / 9.0
			var p := axis * s * (0.23 - 0.137 * f) + Vector3.BACK * (0.18 + f * minf(0.69, speed * 0.026))
			out.append(VoxelShape.cube(p, 0.073 - f * 0.052, TEAL if i % 3 else BRASS, 0.71))
	return out


static func _beam(out: Array, a: Vector3, b: Vector3, x: Vector3, t: float, small: bool) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.74), 1, 32)
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var end := a.lerp(b, float(i + 1) / n)
		_bar(out, p, end, 0.064, WHITE, 0.78)
		var offset := x * (0.106 if i % 2 else 0.172)
		_bar(out, p - offset, p + offset, 0.046, TEAL)
		out.append(VoxelShape.cube(p.lerp(end, fposmod(t * 2.1, 1.0)), 0.092, BRASS, 0.83))
	_gauge(out, b, x, UP, 0.195, 0.62, small)


static func _tread(out: Array, at: Vector3, d: Vector3, x: Vector3, t: float) -> void:
	# Four chevrons, heel block and a split toe. The jaws stand off the floor.
	var p := at + UP * 0.068
	for i in 6:
		var mid := p + d * (i - 2.5) * 0.138
		var w := 0.149 if i < 3 else 0.228
		for s: int in [-1, 1]:
			var tip := mid + x * w * s - d * 0.071
			_bar(out, mid, tip, 0.087, STEEL if i % 2 else TEAL)
			out.append(VoxelShape.cube(tip + UP * 0.048, 0.051, BRASS, 0.74))
			if i == 5:
				_bar(out, mid + d * 0.095, tip + d * 0.13, 0.078, WHITE)
	for s: int in [-1, 1]:
		_jaw(out, p + x * s * (0.411 + 0.042 * sin(t * 2.9)) + UP * 0.13, x * s, UP, 0.87, false)


static func _site(out: Array, at: Vector3, d: Vector3, x: Vector3, u: float, t: float, high: bool, small: bool) -> void:
	var h := 0.24 + 1.46 * smoothstep(0.0, 1.0, u)
	var foot := at + UP * 0.092
	var top := foot + UP * h
	if high:
		_bar(out, foot, top, 0.194, WHITE, 0.62)
		for s: int in [-1, 1]:
			var lug := foot + x * s * 0.32
			_bar(out, lug, foot + UP * h * 0.44, 0.102, STEEL)
			_bar(out, lug, foot, 0.093, BRASS)
		var size := 0.35 + 0.47 * u + 0.073 * sin(2.48 * t)
		_palm(out, top, -d, size, 0.21 + 0.14 * cos(2.48 * t))
		_gauge(out, top, x, UP, 0.54 * size, 1.1, small)
	else:
		# A plane with open windows through which the reaching hand is visible.
		for s: int in [-1, 1]:
			var rib := x * 0.266 * s
			_bar(out, foot + rib, top + rib, 0.059, STEEL, 0.19)
			_bar(out, foot + rib, top - rib, 0.034, SHADE, 0.34)
			out.append(VoxelShape.cube(foot + rib + UP * h * fposmod(t * 0.51, 1.0), 0.097, WHITE, 0.79))
		_rack(out, top, x, UP, 0.322)
		_gauge(out, foot + UP * h * 0.54, x, UP, 0.202 + 0.056 * sin(2.4 * t), 0.83, small)


## The post can touch beyond its base. Survey marks show the edge before
## the hand opens. Only the four corner stakes stand proud of the floor.
static func _reach(out: Array, at: Vector3, d: Vector3, radius: float, u: float) -> void:
	for i in 8:
		var axis := d.rotated(UP, i * TAU / 8.0)
		var end := at + axis * radius + UP * 0.054
		var tangent := axis.cross(UP)
		_bar(out, end - tangent * 0.134, end + tangent * 0.134, 0.053, TEAL)
		_bar(out, end, end - axis * 0.188, 0.053, WHITE)
		if i % 2 == 1:
			_bar(out, end, end + UP * (0.071 + 0.122 * u), 0.064, BRASS)
		for n in range(1, 5):
			var p := end - axis * (n * 0.207)
			out.append(VoxelShape.cube(p, 0.044 if n % 2 else 0.067, SHADE, 0.61))


static func _guard(out: Array, c: Node, d: Vector3, x: Vector3, t: float) -> void:
	var side := "R" if c.ev.hand == Stroke.Hand.LEFT else "L"
	var f: Node = c.source
	if not is_instance_valid(f) or not f.arm.has(side):
		return
	for p: Node in [f.arm[side].fore, f.arm[side].upper]:
		if not is_instance_valid(p) or p.severed or p.missing or p.hanging:
			return
	var at: Vector3 = f.hand_world(side) + d * 0.146
	var gap := 0.223 + sin(2.19 * t) * 0.016
	for s: int in [-1, 1]:
		var elbow := at + x * gap * s
		_bar(out, elbow, at - UP * 0.233, 0.056, STEEL)
		_bar(out, elbow + d * 0.043, at - UP * 0.233 + d * 0.043, 0.046, TEAL, 0.74)
		_bar(out, elbow, elbow + UP * 0.212, 0.064, WHITE, 0.68)
		out.append(VoxelShape.cube(elbow, 0.088, BRASS, 0.59))
	_rack(out, at + UP * 0.212, x, UP, gap)


static func paint(c: Node, out: Array, t: float) -> void:
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	if c.coat > 0.0:
		_guard(out, c, d, x, t)
	if not c.ray.is_empty():
		_beam(out, c.ray.from, c.ray.to, x, t, c.small)
	if not c.trap.is_empty():
		_tread(out, c.trap.at, d, x, t)
	for q: Dictionary in c.sites:
		var u := clampf(float(c.age) / maxf(0.01, float(q.ready)), 0.0, 1.0)
		_site(out, q.at, d, x, u, t, c.spec.form == "raise", c.small)
		if c.spec.form == "raise":
			_reach(out, q.at, d, float(c.cfg.rise_m), u)
	if c.spec.form == "nova" and c.age < 0.32 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var u := float(c.age) / 0.32
		for i in 6:
			var axis := d.rotated(UP, i * TAU / 6.0)
			var p: Vector3 = c.source.torso.global_position + axis * float(c.cfg.nova_m) * u
			_gauge(out, p, axis.cross(UP), UP, 0.12 + u * 0.23, 0.9 - u * 0.36, c.small)
	for q: Dictionary in c.prints:
		var u := clampf((float(c.age) - float(q.t)) / 0.36, 0.0, 1.0)
		for i in 12:
			var v := x.rotated(d, i * TAU / 12.0) - d * (0.15 + 0.21 * (i % 3))
			var p: Vector3 = q.at + v * (0.08 + 0.44 * u) - UP * 0.37 * u * u
			out.append(VoxelShape.cube(p, 0.083 * (1.0 - 0.91 * u), WHITE if i % 3 else BRASS, 0.74))
	for q: Dictionary in c.loads:
		if not is_instance_valid(q.part) or q.part.missing or q.part.severed:
			continue
		var u := smoothstep(0.0, 0.226, float(c.age) - float(q.start))
		var small := float(q.factor) < 1.0
		var gap := lerpf(0.34 if small else 0.126, 0.119 + 0.087 * float(q.factor), u)
		_gauge(out, q.at, x, UP, gap, 0.65 if small else 0.97, small)
	for q: Dictionary in c.snaps:
		var u := clampf((float(c.age) - float(q.t)) / 0.32, 0.0, 1.0)
		if u >= 1.0:
			continue
		for s: int in [-1, 1]:
			var p: Vector3 = q.at + x * s * (0.16 + 0.37 * u) + UP * (0.49 - u) * u
			_jaw(out, p, x * s, UP.rotated(x, u * s * 2.6), 0.84 - 0.76 * u, true)
