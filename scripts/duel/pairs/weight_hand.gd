extends RefCounted
## A two-tone violet palm and separate articulated fingers. The glow
## sits in the palm instead of drawing an air trail behind the spell.
const UP := Vector3.UP
const INK := Color("291747")
const WICK := Color("7141a1")
const LILAC := Color("c990ff")
const HOT := Color("ffdfec")
const SKY := Color("73cff6")
const LIGHT := [LILAC, HOT, SKY]
const DEEP := [INK, WICK, LILAC]


static func look() -> Dictionary:
	return {"chunks": DEEP, "sparks": LIGHT, "shape":"block", "light": LILAC, "n": 11}


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":LIGHT, "cold":DEEP, "emit":0.72, "size":0.043, "fill":0.079, "top":0.54,
		"climb_s":0.09, "burn_s":0.13, "linger_s":0.37}


static func palm(out: Array, a: Vector3, d: Vector3, s: float, bend: float, ground := false) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var normal := UP if ground else -UP
	var unit := s * 0.155
	for i in range(-2, 3):
		for j in range(-2, 2):
			var p := a + side * (i * unit) + d * (j * unit)
			var c := INK if ground else WICK
			out.append(VoxelShape.cube(p, unit, LILAC if i == 0 else c, 0.52))
			if not ground and i * i + j * j < 3:
				out.append(VoxelShape.cube(p - normal * unit * 0.7, unit, HOT, 1.46))
	for i in 5:
		var reach: float = [0.68, 0.88, 1.0, 0.86, 0.69][i]
		var axis := (d + side * float(i - 2) * 0.14).normalized()
		var at := a + d * unit * 1.46 + side * (i - 2) * unit
		if i == 0:
			axis = (-side + d * 0.23).normalized()
			at -= d * unit * 1.9
		for j in 5:
			var theta := bend * (1.05 + float(j) * 0.34)
			at += (axis * cos(theta) + normal * sin(theta)) * unit * reach
			out.append(VoxelShape.cube(at, unit * 0.88, HOT if j == 4 else LILAC, 1.36 if j == 4 else 0.77))


static func jet(t: float, _speed: float) -> Array:
	var out := []
	palm(out, Vector3.ZERO, Vector3.FORWARD, 0.47, 0.69 + sin(t * 9.2) * 0.1)
	for i in 12:
		var a := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * i / 12.0 + t * 3.79)
		out.append(VoxelShape.cube(a * 0.16, 0.045, WICK if i % 3 else SKY, 0.83))
	return out


static func seals(c: Node, out: Array) -> void:
	if not c.trap.is_empty():
		palm(out, c.trap.at + UP * 0.039, c.flat_aim(), 0.39, 0.0, true)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var inv: Vector3 = c.source.torso.global_position
		var arm: Vector3 = c.flat_aim().cross(UP)
		for j: int in [-1, 1]:
			palm(out, inv + arm * 0.35 * j, c.flat_aim(), 0.36, 0.81)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		for i in 49:
			var u := fposmod(i / 49.0 + float(c.age) * 1.6, 1.0)
			out.append(VoxelShape.cube(a.lerp(b, u), 0.072, LILAC if i % 3 else HOT, 1.18))


static func rolling(c: Node, q: Dictionary, out: Array) -> void:
	var t := float(c.age) - float(q.t)
	var n: int = q.stock.size() + q.loose.size()
	var size := minf(0.51, 0.19 + float(n) * 0.033)
	var at: Vector3 = q.at + UP * float(q.lift)
	var axis: Vector3 = q.axis
	palm(out, at + UP * (size + 0.27), axis, size + 0.54, 0.63 + 0.12 * sin(t * 4.6))
	for i in 36:
		var u := i / 36.0
		var phase := u * TAU + t * 3.25
		var d := Vector3.RIGHT.rotated(UP, phase)
		var p := at + d * size + UP * (sin(phase * 2.0 + t) * size * 0.59)
		out.append(VoxelShape.cube(p, size * 0.43, LILAC if i % 4 == 0 else INK, 0.67))
		out.append(VoxelShape.cube(at + d * size * 0.44, size * 0.64, WICK, 0.38))
		if i % 2 == 0:
			var scale_ := fposmod(u * 1.39 - t * 1.36, 1.0)
			var foot: Vector3 = q.at + d * float(q.radius) * scale_
			out.append(VoxelShape.cube(foot + UP * 0.049, 0.075, SKY, 0.9))
			out.append(VoxelShape.cube(foot.lerp(at, 0.11) + UP * 0.06, 0.054, LILAC, 0.97))


static func sign_at(c: Node, q: Dictionary, out: Array) -> void:
	var u := clampf((float(c.age) - float(q.born)) / maxf(0.001, float(q.due) - float(q.born)), 0.0, 1.0)
	var lead: Vector3 = c.flat_aim()
	var size := minf(1.28, float(q.r) * 0.84)
	palm(out, q.at + UP * 0.053, lead, size, 0.0, true)
	var altitude := float(c.cfg.drop_m) * (1.0 - u * u * u) + 0.24 if c.sky else 0.57
	if q.lifted:
		altitude = 2.01 + sin(float(c.age) * 6.47) * 0.12
	var at: Vector3 = q.at + UP * altitude
	palm(out, at, lead, size * 0.89, 0.53 * (1.0 - u))
	for j in 7:
		var side := lead.cross(UP) * (float(j - 3) * 0.12)
		var lower := at + side + UP * (0.1 + 0.056 * cos(j * 2.08))
		out.append(VoxelShape.cube(lower, 0.099, SKY, 0.96))
