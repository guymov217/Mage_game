extends RefCounted
## Heavy seeds turn like rough millstones. The reverse order opens
## a warm ivory husk with a pointed red bud growing through the middle.
const UP := Vector3.UP
const HONEY := Color("ffcc52")
const LIME := Color("bce766")
const MOSS := Color("517b39")
const SAP := Color("9e5933")
const LEAF := Color("26aa6d")
const PETAL := Color("f56d62")
const SHELL := [Color("55382e"), Color("91503b"), Color("c58248"), Color("eeb069")]
const STEM := [Color("246542"), Color("569837"), LIME, Color("94c64f")]
const BUD := [Color("bf3456"), PETAL, Color("ffc784"), Color("ffe4ae")]


static func flare(heavy: bool) -> Dictionary:
	return {"chunks": SHELL if heavy else STEM, "sparks": STEM if heavy else BUD,
		"light": HONEY if heavy else PETAL, "n": 14}


static func stain(heavy: bool) -> Dictionary:
	return {"kind": "plaster", "colors": STEM if heavy else BUD, "cold": SHELL if heavy else STEM,
		"size": 0.065 if heavy else 0.044, "fill": 0.17, "emit": 0.37,
		"climb_s": 0.21, "burn_s": 0.23, "linger_s": 0.48, "top": 0.69 if heavy else 0.91}


static func sprig(out: Array, at: Vector3, way: Vector3, s: float, hue := LIME) -> void:
	if s < 0.006:
		return
	for i in 4:
		var k := float(i) / 3.0
		var p := at + (way * (k * 2.7) + UP * sin(PI * k) * 0.59) * s
		out.append(VoxelShape.cube(p, s * [0.72, 1.27, 1.05, 0.54][i], MOSS.lerp(hue, k), k * 0.46))


static func cord(out: Array, a: Vector3, b: Vector3, width: float, sag: float, t: float, braided := true) -> void:
	var d := a.direction_to(b)
	if d.is_zero_approx() or width < 0.004:
		return
	var side := d.cross(UP if absf(d.y) < 0.92 else Vector3.RIGHT).normalized()
	var top := side.cross(d)
	var steps := clampi(ceili(a.distance_to(b) / width), 4, 34)
	for i in steps + 1:
		var u := float(i) / steps
		var at := a.lerp(b, u) - UP * (sin(PI * u) * sag)
		var turn := TAU * 1.95 * u + t * 2.7
		var cross := width * 0.43 * (cos(turn) * side + sin(turn) * top)
		out.append(VoxelShape.cube(at + cross, width * 1.19, STEM[1 if i % 3 else 0], 0.11))
		if braided:
			out.append(VoxelShape.cube(at - cross, width * 0.91, HONEY if i % 6 == 0 else LIME, 0.47))
		if i % 7 == 3:
			sprig(out, at, (side * cos(turn) + top * sin(turn)).normalized(), width * 0.83)


static func stone(out: Array, at: Vector3, r: float, angle: float) -> void:
	var step := r * 0.63
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var d := Vector3(x, y, z)
				if d.length_squared() == 3.0 or d.is_zero_approx():
					continue
				var k := posmod(37 * x + 21 * z + y * 11, 3)
				var p := at + d.rotated(Vector3.BACK, -angle) * step
				out.append(VoxelShape.cube(p, step * (1.06 + 0.08 * k), SHELL[k] if y < 1 else MOSS, 0.04))
	for i in 14:
		var radial := Vector3.RIGHT.rotated(Vector3.BACK, angle + i * TAU / 14.0)
		var p := at + (radial + Vector3.BACK * sin(i * 0.91) * 0.38) * r
		out.append(VoxelShape.cube(p, r * 0.32, HONEY if i % 4 == 0 else STEM[1], 0.42))
	sprig(out, at + UP * r, Vector3(0.82, 0.65, 0.0), r * 0.31)
	sprig(out, at + UP * r, Vector3(-0.87, 0.3, 0.18), r * 0.23)


static func weight(t: float, speed: float) -> Array:
	var out := []
	stone(out, Vector3.ZERO, 0.223, t * speed * 0.72)
	for i in 7:
		var v := Vector3.BACK * (0.19 + 0.085 * i) + Vector3(0, 0.06, 0).rotated(Vector3.BACK, t * 8.0 + i)
		out.append(VoxelShape.cube(v, 0.087 - 0.009 * i, HONEY if i % 3 == 0 else LIME, 0.61))
	return out


static func kernel(t: float, speed: float) -> Array:
	var out := []
	for i in 4:
		var radial := Vector3.UP.rotated(Vector3.BACK, i * PI * 0.5 + t * 5.2)
		for j in 8:
			var k := float(j) / 7.0
			var p := Vector3.BACK * (k * 0.48 - 0.22) + radial * (0.025 + sin(k * PI) * 0.105)
			out.append(VoxelShape.cube(p, 0.082, BUD[i] if j < 2 else SHELL[(i + j) % 4], 0.23 if j < 2 else 0.04))
		sprig(out, Vector3.BACK * 0.14, radial * 0.7 + Vector3.BACK, 0.071, LEAF)
	for i in 8:
		out.append(VoxelShape.cube(Vector3.BACK * (0.22 + i * minf(0.083, speed * 0.004)), 0.082 - i * 0.009, PETAL, 0.54))
	return out


static func calm(c: Node) -> bool:
	return is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)


static func base(c: Node, out: Array) -> void:
	var heavy: bool = c.spec.subject == "earth"
	var t: float = 0.0 if calm(c) else c.age
	if not c.lash.is_empty():
		var start: Vector3 = c.lash.from
		var end: Vector3 = c.lash.to
		var length := start.distance_to(end)
		if length > 1.45:
			start += start.direction_to(end) * 1.35
			var count := clampi(ceili(length / 2.1), 1, 9)
			for i in count:
				var a := start.lerp(end, float(i) / count)
				var b := start.lerp(end, float(i + 1) / count)
				cord(out, a, b, 0.065 if heavy else 0.053, 0.04 if heavy else 0.11, t + i)
				if heavy:
					out.append(VoxelShape.cube(b, 0.144, SHELL[2], 0.15))
			stone(out, end, 0.16 if heavy else 0.11, t * 3.0)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side: String in ["L", "R"]:
			if not c.source.arm.has(side):
				continue
			var p: VoxelPart = c.source.arm[side].fore
			if not is_instance_valid(p) or p.severed:
				continue
			for i in 16:
				var local := Vector3.RIGHT.rotated(UP, i * 0.99) * (p.half_ext.x + 0.053)
				local.y = lerpf(-p.half_ext.y, p.half_ext.y, i / 15.0)
				out.append(VoxelShape.cube(p.to_global(local), 0.084, SHELL[i % 4] if heavy else STEM[i % 4], 0.12))
				if i % 4 == 1:
					sprig(out, p.to_global(local), (p.global_basis * local).normalized(), 0.043, LIME if heavy else PETAL)
	for e: Dictionary in c.pulse:
		var u := clampf((float(c.age) - float(e.born)) / 0.48, 0.0, 1.0)
		var n := 7 if e.fan else 13
		for i in n:
			var turn := lerpf(-0.86, 0.86, float(i) / (n - 1)) if e.fan else TAU * i / n
			var d := (e.way as Vector3).rotated(UP, turn)
			var at: Vector3 = e.at + d * e.span * (1.0 - (1.0 - u) * (1.0 - u))
			var height := sin(PI * u) * (0.3 if heavy else 0.52)
			for j in 5:
				var p := at + d * ((j - 3) * 0.084) + UP * (0.04 + height * 0.22 * j)
				out.append(VoxelShape.cube(p, (0.084 + 0.016 * j) * (1.0 - u * 0.72), SHELL[j % 4] if heavy else STEM[j % 4], 0.12))
			sprig(out, at + UP * height, d + UP, 0.071 * (1.0 - u), HONEY if heavy else PETAL)


static func fetters(c: Node, out: Array) -> void:
	var t: float = 0.0 if calm(c) else c.age
	var front: Vector3 = c.flat_aim()
	var side := front.cross(UP)
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		var reveal := smoothstep(0.0, 0.22, float(c.age) - i * 0.013)
		var h := (0.78 if i % 2 == 1 else 1.13) * reveal
		for k in 5:
			var centre := a + UP * (k + 0.5) * h / 5.0
			for j in [-1, 0, 1]:
				var p: Vector3 = centre + side * 0.234 * j + front * sin(i * 1.28 + k) * 0.03
				out.append(VoxelShape.cube(p, 0.254, MOSS if k == 4 else SHELL[(k + i) % 3], 0.045))
		stone(out, a + UP * (h + 0.17), 0.223, i * 1.6)
		if i > 0:
			var b: Vector3 = c.posts[i - 1]
			cord(out, a + UP * h, b + UP * (0.78 if i % 2 == 0 else 1.13) * reveal, 0.062, 0.19, t)
	var waiting: Array = c.sleepers.duplicate()
	if not c.trap.is_empty():
		waiting.append(c.trap)
	if c._raised_at.is_finite():
		waiting.append({"at": c._raised_at})
	for e: Dictionary in waiting:
		var centre: Vector3 = e.at + UP * 0.18
		stone(out, centre, 0.234, 0.04 * sin(t * 5.0))
		for i in 5:
			var d := front.rotated(UP, TAU * i / 5.0)
			var joint: Vector3 = e.at + d * 0.48 + UP * 0.065
			cord(out, centre, joint, 0.052, 0.04, t)
			sprig(out, joint, d + UP * 0.86, 0.102)
	for chain: Dictionary in c.chains:
		if not is_instance_valid(chain.leg):
			continue
		var ankle: Vector3 = chain.leg.global_position
		for w: Dictionary in chain.weights:
			var weight_at: Vector3 = w.p.pos
			stone(out, weight_at, w.r, w.angle)
			var sag := clampf(0.22 - ankle.distance_to(weight_at) * 0.18, 0.012, 0.14)
			cord(out, weight_at, ankle, 0.062, sag, t)
		for i in 22:
			var u := float(i) / 21.0
			var world := ankle + front.rotated(UP, TAU * 2 * u) * 0.138 + UP * (0.26 * u - 0.112)
			out.append(VoxelShape.cube(world, 0.079, HONEY if i % 5 == 0 else STEM[i % 4], 0.39))
