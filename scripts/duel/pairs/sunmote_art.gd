extends RefCounted
## A gilded, pointy sun over lilac silk. The vanes part and the bright
## flecks blow away from the light. In shade they fold like a parasol.
const UP := Vector3.UP
const GOLD := Color("ffb635")
const WHITE := Color("fffbe0")
const PEACH := Color("ff8c56")
const LILAC := Color("e6d8ff")
const IRIS := Color("bb87fd")
const PLUM := Color("744391")
const GLINT := [WHITE, GOLD, LILAC, IRIS]


static func dust() -> Dictionary:
	return {"kind": "plaster", "colors": [IRIS, LILAC, WHITE], "cold": [IRIS, GOLD], "emit": 0.63,
		"size": 0.049, "fill": 0.13, "climb_s": 0.18, "burn_s": 0.14, "linger_s": 0.82, "top": 1.0, "run_m": 0.53}


static func _needle(out: Array, a: Vector3, b: Vector3, w: float, t: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / maxf(0.025, w)), 2, 280)
	for i in n:
		var p := a.lerp(b, float(i) / n)
		out.append(VoxelShape.cube(p, w * 1.09, WHITE, 1.45))
		if i % 3 == 0:
			out.append(VoxelShape.cube(p + UP * w * (1.25 + sin(t * 14.0 + i)), w * 0.56, GOLD, 0.85))


static func _star(out: Array, at: Vector3, w: float, t: float) -> void:
	# Two perpendicular wheels of tapering rays read in both views.
	out.append(VoxelShape.cube(at, w * 0.71, WHITE, 1.62, 0.72))
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		for i in 8:
			var angle := TAU * i / 8.0 + t * 0.76
			var ray := axis * cos(angle) + UP * sin(angle)
			for j in (6 if i % 2 == 0 else 4):
				var r := 0.36 + 0.134 * j
				var sz := (0.22 - 0.023 * j) * w
				out.append(VoxelShape.cube(at + ray * r * w, sz, GOLD if j >= 2 else WHITE, 1.13))
			if i % 2 == 0:
				out.append(VoxelShape.cube(at + ray * w * 1.38, w * 0.091, PEACH, 0.79))


static func _vane(out: Array, m: Dictionary, t: float) -> void:
	var drift: Vector3 = m.vel
	var lean := drift.limit_length(4.0) * 0.095
	var fan := 0.25 if m.shade else 1.0
	var at: Vector3 = m.at
	# A six-fold rising plume tapers from the ankle to the top of
	# the robe and sweeps back when the body accelerates.
	for i in 6:
		var az := t * 2.1 + TAU * i / 6.0
		var root := Vector3(cos(az), 0.0, sin(az))
		for j in 12:
			var u := j / 11.0
			var axis := root.rotated(UP, 0.71 * u)
			var p := at + axis * (0.34 + (0.12 + 0.29 * u * u) * fan) - lean * u * u
			p.y += -0.76 + 1.36 * u + 0.109 * sin(t * 3.5 + az)
			var tone := PLUM if m.shade else (WHITE if j >= 10 else IRIS)
			out.append(VoxelShape.cube(p, 0.106 - 0.053 * u, tone, fan * 0.78))
			if j > 1 and j < 10:
				var wing := axis.cross(UP) * (0.11 * sin(PI * u) + 0.027)
				out.append(VoxelShape.cube(p + wing, 0.093, PLUM if m.shade else LILAC, 0.42 * fan))
	# Dust leaves the actual pressure sources' far side. No invisible
	# lamp locators beyond cover, only a local wake around the body.
	for v: Dictionary in m.from:
		var d: Vector3 = v.dir
		var side := d.cross(UP)
		for i in 13:
			var u := fposmod(t * (1.17 + minf(0.68, float(v.k) * 0.079)) + i * 0.396, 1.0)
			var p := at + d * (0.22 + u * 1.03) + side * sin(i * 4.7) * (0.24 + 0.13 * u)
			p.y += (i % 5 - 2.0) * 0.24 + sin(u * PI) * 0.17
			out.append(VoxelShape.cube(p, (1.0 - 0.73 * u) * 0.067, WHITE if i % 3 else GOLD, 0.82))
	if not m.shade:
		var d := (m.force as Vector3).slide(UP).normalized()
		if not d.is_zero_approx():
			_star(out, at - d * 0.47 + UP * 0.53, 0.118, t)
		for i in 18:
			var u := fposmod(t * 1.8 + 0.349 * i, 1.0)
			var p := at + Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * (0.37 + 0.13 * u)
			p += UP * (u * 1.23 - 0.69) - lean * (0.17 + u)
			out.append(VoxelShape.cube(p, 0.059 - u * 0.034, GLINT[i % 4], 0.93))


static func _rune(out: Array, centre: Vector3, r: float, t: float, armed: bool) -> void:
	# A compass inlaid in the floor. Some long points alternate
	# with short ones, the other edge of each casts a violet tooth.
	var step := minf(0.115, r / 8.0)
	for i in 12:
		var a := TAU * i / 12.0
		var axis := Vector3(cos(a), 0, sin(a))
		var side := axis.cross(UP)
		for j in (9 if i % 3 == 0 else 6):
			var p := centre + axis * (j + 0.35) * step + UP * 0.043
			out.append(VoxelShape.cube(p, step * 0.97, GOLD if armed else PLUM, 0.46 if armed else 0.0))
			if j > 1 and j < 5:
				out.append(VoxelShape.cube(p + side * step, step * 0.78, IRIS, 0.38))
	_star(out, centre + UP * (0.19 + 0.055 * sin(4.0 * t)), 0.148, t)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for m: Dictionary in c.motes:
		_vane(out, m, t)
	for q: Dictionary in c.rays:
		_needle(out, q.a, q.b, 0.07 * clampf(sqrt(float(q.k)), 0.67, 1.0), t)
	for point: Dictionary in c.lights:
		if not point.has("nova"):
			_star(out, point.at, 0.17, t)
			continue
		var u := clampf(t / 0.46, 0.0, 1.0)
		for i in 18:
			var a := i * TAU / 18.0
			var p: Vector3 = point.at + Vector3(cos(a), 0, sin(a)) * float(point.nova) * u
			p.y += 0.21 * sin(a * 3.0) - 0.22 * u
			for j in 6:
				var q := p + UP * (j - 2.0) * 0.106
				out.append(VoxelShape.cube(q, 0.15 - 0.073 * u, GOLD if j in [0, 5] else LILAC, 0.9))
	if c.sun.is_finite():
		var pos: Vector3 = c.sun + UP * 0.07 * sin(t * 3.1)
		_star(out, pos, 0.56, t)
		for i in 31:
			var a := 2.399 * i + t * 1.9
			var p := pos + Vector3(cos(a), 0.35 * sin(a * 2.0), sin(a)) * (0.79 + 0.13 * sin(i * 1.5))
			out.append(VoxelShape.cube(p, 0.079, LILAC if i % 4 else GOLD, 0.91))
	if not c.trap.is_empty():
		_rune(out, c.trap.at, float(c.trap.r), t, t >= float(c.trap.arm))
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		var h := float(c.cfg.wall_height_m) * (1.0 - 0.093 * absf(i - 3.0))
		for j in 18:
			var u := j / 17.0
			var p := base + UP * u * h
			var sz := 0.125 + 0.048 * sin(PI * u)
			out.append(VoxelShape.cube(p, sz, WHITE if j % 3 else GOLD, 0.87))
			for side in [-1.0, 1.0]:
				var lace := Vector3(cos(t + u * 5.8), 0, sin(t + u * 5.8)) * (0.26 * sin(PI * u) + 0.09)
				out.append(VoxelShape.cube(p + lace * float(side), 0.082, IRIS, 0.56))
		_star(out, base + UP * h, 0.22, t + i)
