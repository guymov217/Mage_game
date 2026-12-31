extends RefCounted
## Folded leaves. Every wake is drawn from the real path of a body.
const UP := Vector3.UP
const LEAF := Color("8fa27c")
const MINT := Color("d9e4bd")
const WHITE := Color("fcfff1")
const LILAC := Color("cfc9dc")
const STEM := Color("77748a")
const GREY := [Color("aab6bb"), Color("dde6e8"), Color("8d999f")]
const DUST := [Color("8d8170"), Color("a39a8a"), Color("6d6658")]


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[LILAC, LEAF, MINT], "cold":[WHITE, MINT], "size":0.053,
		"fill":0.11, "emit":0.39, "climb_s":0.14, "burn_s":0.25, "linger_s":0.47, "top":0.87}


static func _leaf(out: Array, at: Vector3, d: Vector3, wing: Vector3, size: float) -> void:
	# One dark and one light facet on either side of a white midrib.
	for j in 6:
		var u := j / 5.0
		var p := at + size * (d * u + wing * u * u * 0.28)
		out.append(VoxelShape.cube(p, size * (0.19 if j < 5 else 0.125), WHITE, 0.89))
		if j in [1, 2, 3, 4]:
			var bend := wing * sin(PI * u) * size * 0.19
			out.append(VoxelShape.cube(p + bend, size * 0.23, LEAF, 0.29))
			out.append(VoxelShape.cube(p - bend, size * 0.21, MINT, 0.64))


static func _prop(out: Array, foot: Vector3, ahead: Vector3, turn: float, h: float, size: float) -> void:
	var side := ahead.cross(UP)
	for i in 16:
		var u := i / 16.0
		var p := foot + UP * (h * u) + side * (0.12 * sin(turn - u * TAU))
		out.append(VoxelShape.cube(p, 0.125 - 0.038 * u, STEM if i % 3 else LILAC, 0.27))
	var at := foot + UP * h + side * (0.12 * sin(turn))
	out.append(VoxelShape.cube(at, 0.21, LILAC, 0.64))
	out.append(VoxelShape.cube(at + ahead * 0.09, 0.112, WHITE, 1.18))
	for i in 3:
		var a := turn + TAU * i / 3.0
		var d := side * cos(a) + UP * sin(a)
		_leaf(out, at + d * 0.09, (d + ahead * 0.32).normalized(), d.cross(ahead), size)
		for j in 6:
			var edge := at + d.rotated(ahead, 0.12 * j) * (size + 0.18) + ahead * 0.15
			out.append(VoxelShape.cube(edge, 0.066 - j * 0.007, MINT if j < 3 else LILAC, 0.61))


## Three long grey ribbons that lie along the way he really flew, one at each shoulder and one at his middle, and leaves in them.
static func _wake(out: Array, path: Array, axis: Vector3, t: float, k: float) -> void:
	for i in range(1, path.size()):
		var u := (i + 1.0) / path.size()
		var a: Vector3 = path[i - 1]
		var b: Vector3 = path[i]
		var n := clampi(ceili(a.distance_to(b) / 0.055), 1, 9)
		for r in 3:
			var off := axis * (r - 1.0) * 0.34
			for j in n:
				var s := (i - 1.0 + float(j) / n)
				var p := a.lerp(b, float(j) / n) + off * (1.0 + 0.25 * sin(s * 0.5 + r)) + Vector3.UP * (0.2 * sin(s * 0.62 - t * 3.0 + r * 2.1) + (r - 1.0) * 0.12)
				out.append(VoxelShape.cube(p, (0.036 + 0.036 * u) * k, GREY[r], 0.5))
		if i % 3 == 0:
			_leaf(out, b + axis * (0.55 * sin(i * 2.3)) + Vector3.UP * 0.4 * cos(i * 1.7), Vector3.UP.rotated(axis, t * 3.0 + i), axis, 0.3 * k)


static func _breath(out: Array, c: Node, g: Dictionary) -> void:
	var hi: float = c.wind.head(g)
	var lo: float = c.wind.tail(g)
	var n := 18 if g.ring else 7
	for i in n:
		var d: Vector3 = g.dir
		if g.ring:
			d = d.rotated(UP, TAU * i / n)
		else:
			d = d.rotated(UP, lerpf(-g.half, g.half, float(i) / (n - 1)))
		var side := d.cross(UP).normalized()
		var v := TAU * i / 6.0 + float(c.age) * 8.0
		for j in 9:
			var u := j / 8.0
			var r := lerpf(lo, hi, u)
			var a := v + u * 3.95
			var bend := side * cos(a) + UP * sin(a)
			var p: Vector3 = g.from + d * r + bend * minf(0.34, r * 0.21)
			out.append(VoxelShape.cube(p, 0.029 + u * 0.059, LILAC if i % 3 else MINT, 0.65))
			if j == 8:
				_leaf(out, p, d.rotated(side, a), side, 0.315)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	for g: Dictionary in c.wind.gusts:
		_breath(out, c, g)
	for i in c.vanes.size():
		var h: float = c.cfg.rotor_m * (0.88 + 0.16 * sin(i * 1.58)) * clampf(t / c.cfg.arm_s, 0.12, 1.0)
		_prop(out, c.vanes[i], aim, t * 6.4 + 1.71 * i, h, 0.49)
		if c.spec.form == "raise":
			for j in 11:
				var u := fposmod(t * 0.73 + j * 0.398, 1.0)
				var d := aim.rotated(UP, -TAU * u - j)
				_leaf(out, c.vanes[i] + UP * (0.12 + u * 2.0) + d * (1.43 - u), d.cross(UP), UP, 0.27)
	if not c.trap.is_empty():
		for i in 3:
			var d := aim.rotated(UP, TAU * i / 3.0 + t * 0.48)
			_leaf(out, c.trap.at + UP * 0.055 + d * 0.16, d, d.cross(UP), 0.68)
	for q: Dictionary in c.rides:
		_wake(out, q.path, q.axis, t, 1.0)
		for i in 7:
			var d := UP.rotated(q.axis, (t - q.born) * 5.5 + TAU * i / 7.0)
			var at: Vector3 = q.at + d * 0.74 + q.axis * sin(1.9 * i + t) * 0.36
			_leaf(out, at, (q.axis as Vector3).cross(d), q.axis, 0.29)
	for q: Dictionary in c.ribbons:
		_wake(out, q.path, q.axis, t, 1.0 - clampf((t - q.born) / c.cfg.after_s, 0.0, 1.0))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 7:
			var d := side.rotated(UP, -3.4 * t - i * 1.71)
			_leaf(out, c.source.torso.global_position + d * 0.38 + UP * (i * 0.16 - 0.71), d.cross(UP), UP, 0.23)
