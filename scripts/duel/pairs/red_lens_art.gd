extends RefCounted
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const ROSE := Color("ff5461")
const AMBER := Color("ffb43d")
const RUBY := [Color("620d2e"), Color("ab112e"), Color("eb1936"), ROSE]


# A convex stack of split glass ribs. Their facets step back towards
# the brass jaws, with three hairlines meeting ahead of the meniscus.
static func lens(out: Array, a: Vector3, d: Vector3, k: float, t: float) -> void:
	var x := d.cross(UP).normalized() if absf(d.y) < 0.98 else Vector3.RIGHT
	x = x.rotated(d, 0.21 + sin(t * 3.7) * 0.14)
	var y := x.cross(d)
	for i in range(-4, 5):
		var u := i / 4.0
		var h := 0.22 - 0.16 * u * u
		var spine := a + (x * u * 0.28 + d * (0.10 - 0.14 * u * u)) * k
		for sign_: int in [-1, 1]:
			var end := spine + (y * h * sign_ - d * 0.054) * k
			Ink.line(out, spine + y * sign_ * 0.027 * k, end, 0.054 * k, RUBY[(i + 5 + sign_) % 3], 0.62)
			out.append(VoxelShape.cube(end, k * 0.059, AMBER if i % 2 == 0 else ROSE, 0.95))
			if (i == 0 and sign_ < 0) or (sign_ == 1 and abs(i) == 4):
				Ink.line(out, end, a + d * 0.44 * k, 0.023 * k, ROSE, 0.99)
	out.append(VoxelShape.cube(a + d * 0.16 * k, k * 0.113, RUBY[0], 0.28))
	out.append(VoxelShape.cube(a + d * 0.22 * k, k * 0.061, ROSE, 1.11))


static func pay() -> Dictionary:
	return {"kind":"plaster", "colors":RUBY, "cold":[RUBY[0], ROSE], "size":0.046,
		"fill":0.12, "emit":0.62, "climb_s":0.16, "burn_s":0.31, "linger_s":0.68, "top":0.76}


static func show(c: Node, out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	for q: Dictionary in c.marks + c.fields + ([] if c.trap.is_empty() else [c.trap]):
		var a: Vector3 = q.at + UP * 0.058
		var active := q.has("measure")
		match c.spec.form:
			"wall":
				var top := a + UP * (1.62 + sin(a.dot(x) * 2.0 + t * 2.0) * 0.23)
				lens(out, top, d, 1.52 if active else 1.16, t)
				for i in range(-3, 4):
					var tail := a + x * i * 0.15
					var head := top + x * i * 0.093
					Ink.line(out, head, tail, 0.049, RUBY[(i + 4) % 3])
					out.append(VoxelShape.cube(head.lerp(tail, fposmod(t * 1.4 + i * 0.37, 1.0)), 0.086, ROSE, 0.9))
			"raise":
				for i in 9:
					var side := x.rotated(UP, i * 2.4)
					var prev := a
					for j in 8:
						var u := (j + 1) / 8.0
						var pos := a + side * u * u * 1.16 + UP * (u * 5.2 - u * u * 4.3) * (1.0 if active else 0.41)
						Ink.line(out, prev, pos, 0.064, RUBY[(i + j) % 3])
						prev = pos
					out.append(VoxelShape.cube(prev, 0.108, AMBER, 0.84))
				lens(out, a + UP * (1.54 if active else 0.64), d, 1.78 if active else 0.92, t)
			"rune":
				lens(out, a + UP * 0.06, UP, 1.42, t)
				for v: Vector3 in [x, -x, d, -d]:
					for s: int in [-1, 1]:
						Ink.line(out, a + v * q.r, a + v * 0.42 + v.cross(UP) * s * 0.18, 0.056, ROSE)
			_:
				var axis: Vector3 = (a - c.source.torso.global_position).slide(UP).normalized()
				lens(out, a + UP * 0.72, d if axis.is_zero_approx() else axis, 1.55, t)
	if c.coat > 0.0:
		for s: int in [-1, 1]:
			lens(out, c.source.torso.global_position + x * s * 0.47, d, c.mantle_k * 0.74, t)
	if not c.jet.is_empty():
		var j: Dictionary = c.jet
		var side := (j.dir as Vector3).cross(UP).normalized()
		for i in 38:
			var u := (i + fposmod(t * 6.0, 1.0)) / 38.0
			var pos := (j.from as Vector3).lerp(j.to, u)
			var k: float = c.at_range(pos.distance_to(j.from))
			for s: int in [-1, 0, 1]:
				var offset := side.rotated(j.dir, 5.0 * u + s * 2.09) * k * 0.16
				out.append(VoxelShape.cube(pos + offset, 0.083 / sqrt(k), RUBY[s + 2], 0.93))
		lens(out, j.to, j.dir, c.at_range(j.from.distance_to(j.to)), t)
	for row: Dictionary in c.threads.values():
		if is_instance_valid(row.p):
			var end: Vector3 = row.p.to_global(row.lp)
			if c.age - row.born < 0.42:
				var eye: Vector3 = row.focus
				var bend := eye.lerp(end, 0.42) + UP * 0.12
				Ink.line(out, eye, bend, 0.029, AMBER, 0.88)
				Ink.line(out, bend, end, 0.032, ROSE, 1.06)
			var jet: Vector3 = row.p.global_basis * row.normal * (0.53 + sin(t * 12.0) * 0.12) / sqrt(row.count)
			Ink.line(out, end + jet, end, 0.039, ROSE, 0.83)
			Ink.line(out, end + jet, end + jet * 1.44 - UP * 0.24, 0.033, RUBY[2])
	for q: Dictionary in c.pops:
		lens(out, q.at - d * 0.39, d, q.k * maxf(0.12, 1.0 - (c.age - q.born) * 2.0), t)
