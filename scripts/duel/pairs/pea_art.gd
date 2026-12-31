extends RefCounted
## Boulders of lilac glass with nothing in them, and one pea with everything in it.
const Glass := preload("res://scripts/duel/pairs/parade_glass.gd")
const UP := Vector3.UP
const ROCK := [Color("8f7fb0"), Color("a892cc"), Color("7a6a9c"), Color("b7a6dc")]
const EDGE := Color("e9d6ff")
const HOT := Color("ffc46b")
static var _shell := {}


## A rough round shell, lumpy as a rock, its cells once for each size.
static func shell(r: float) -> Array:
	var key := roundi(r * 100.0)
	if _shell.has(key):
		return _shell[key]
	var s := clampf(r / 4.6, 0.1, 0.42)
	var n := ceili(r * 1.15 / s)
	var cells := []
	for x in range(-n, n + 1):
		for y in range(-n, n + 1):
			for z in range(-n, n + 1):
				var p := Vector3(x, y, z) * s
				var d := p.length()
				var lump := r * (0.93 + 0.09 * sin(p.x / r * 3.1 + 1.0) + 0.08 * sin(p.z / r * 4.3 + p.y / r * 2.7))
				if d <= lump and d > lump - s * 1.25:
					cells.append([p, s, absi(x * 7 + y * 13 + z * 29) % 11])
	_shell[key] = cells
	return cells


static func boulder(out: Array, at: Vector3, r: float, turn: Basis, k := 1.0) -> void:
	for q: Array in shell(r):
		var lit: bool = q[2] == 3 or q[2] == 7
		out.append(VoxelShape.cube(at + turn * (q[0] as Vector3) * k, float(q[1]) * (1.0 if k <= 1.0 else 0.7 / k), EDGE if lit else ROCK[int(q[2]) % 4], 0.34 if lit else 0.05, 0.12, 0.85))


static func ring(out: Array, at: Vector3, r: float, w: float, hue: Color, lit: float, x := Vector3.RIGHT, y := Vector3.BACK) -> void:
	var n := clampi(ceili(TAU * r / (w * 1.4)), 12, 90)
	for i in n:
		var a := TAU * i / n
		out.append(VoxelShape.cube(at + (x * cos(a) + y * sin(a)) * r, w, hue, lit))


static func pea(out: Array, at: Vector3, way: Vector3, t: float) -> void:
	for i in 8:
		var v := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
		out.append(VoxelShape.cube(at + v * 0.026, 0.05, HOT if i % 3 else Color.WHITE, 1.5))
	for i in 12:
		out.append(VoxelShape.cube(at - way * (0.1 + i * 0.085), 0.034 * (1.0 - i / 12.0), HOT, 1.2 * (1.0 - i / 12.0)))


static func show(c: Node, out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	for p: SolidPieces.Piece in c.thrown:
		if p.in_flight():
			pea(out, p.pos, p.vel.normalized(), t)
			Glass._shadow(c, out, p.pos, 0.9)
	for b: Dictionary in c.balls:
		var spin := Basis(x, -(c.age - float(b.born)) * float(b.mps) / float(b.r) * 0.35 + float(b.seed))
		boulder(out, b.at, b.r, spin, smoothstep(0.0, 0.12, c.age - float(b.born)))
	for q: Dictionary in c.pops_:
		var u: float = (c.age - float(q.born)) / 0.35
		for cell: Array in shell(q.r):
			if int(cell[2]) % 3 == 0:
				out.append(VoxelShape.cube(q.at + (cell[0] as Vector3) * (1.0 + 0.7 * u) + UP * u * 0.2, float(cell[1]) * 0.55 * (1.0 - u), EDGE, 0.5))
	for q: Dictionary in c.blows:
		var u: float = (c.age - float(q.born)) / 0.5
		var way: Vector3 = q.way
		var a := way.cross(UP).normalized() if absf(way.y) < 0.9 else Vector3.RIGHT
		ring(out, q.at, 0.15 + 1.9 * sqrt(u), 0.1 * (1.0 - u), Color.WHITE, 1.6 * (1.0 - u), a, a.cross(way).normalized())
		ring(out, q.at - way * 0.1, 0.1 + 1.2 * sqrt(u), 0.13 * (1.0 - u), HOT, 1.2 * (1.0 - u), a, a.cross(way).normalized())
	var exposed: bool = c.exposed
	match c.spec.form:
		"wall":
			for q: Dictionary in c.fields + c.marks:
				# The one at the ankles is the true one.
				for i in 7:
					var p: Vector3 = q.at + x * (i - 3) * 0.16
					out.append(VoxelShape.cube(p + UP * 0.08, 0.15, Glass.LILAC[0], 0.1, 0.1, 0.8))
					out.append(VoxelShape.cube(p + UP * 0.2, 0.08, HOT, 0.9))
				if not exposed:
					for i in 6:
						for j in 17:
							if i in [0, 5] or j == 16 or (i * 5 + j * 3) % 4 == 0:
								var p: Vector3 = q.at + d * 0.55 + x * (i - 2.5) * 0.19 + UP * (j + 0.5) * 0.19
								out.append(VoxelShape.cube(p, 0.19, ROCK[(i + j) % 4] if (i + j) % 5 else EDGE, 0.08, 0.1, 0.8))
		"nova":
			var from: Vector3 = c.feet_point()
			if c.age < 1.1 and not exposed:
				ring(out, from + UP * 1.6, 0.4 + c.age * float(c.cfg.slow_ring_mps), 0.34, ROCK[1], 0.2)
			if c.age < 0.4:
				ring(out, from + UP * 0.24, 0.4 + c.age * float(c.cfg.nova_m) / 0.35, 0.07, HOT, 1.5)
		"rune":
			if not c.trap.is_empty():
				var at: Vector3 = c.trap.at + UP * 0.05
				ring(out, at, 0.34, 0.07, HOT, 1.0)
				ring(out, at, 0.16, 0.06, Color.WHITE, 1.0)
				Glass._shadow(c, out, at, 0.7)
				if not exposed:
					for i in 3:
						var r := [0.75, 1.15, 1.6][i] as float
						var spot := at + d.rotated(UP, i * TAU / 3.0 + 0.5) * (r + 0.75)
						ring(out, spot, r, 0.12, Glass.LILAC[1], 0.7)
						ring(out, spot, r * 0.62, 0.1, EDGE, 0.5)
		"raise":
			if c.tall.is_finite() and c.age < float(c.spec.duration_s):
				var grow: float = smoothstep(0.0, 0.5, c.age)
				if not exposed:
					boulder(out, c.tall + UP * 1.9 * grow + d * 2.4, 1.9, Basis(UP, 0.4), grow)
				for i in 5:
					out.append(VoxelShape.cube(c.tall + Vector3(sin(i * 2.4), 0.6, cos(i * 2.4)) * 0.07, 0.12, HOT if i == 0 else Color("6d6258"), 0.7 if i == 0 else 0.0))
				ring(out, c.tall + UP * 0.04, float(c.cfg.hold_off_m), 0.05, HOT, 0.8)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.09), 4, 170)
		for i in n:
			out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), 0.035, HOT if i % 4 else Color.WHITE, 1.6))
		if not exposed:
			var m := clampi(ceili(a.distance_to(b) / 0.34), 3, 46)
			for i in m:
				var at := a.lerp(b, (i + 0.5) / m)
				for j in 9:
					var turn := TAU * j / 9.0 + i * 0.35 + t * 1.2
					var w := 0.44 + 0.06 * sin(i * 0.9 - t * 5.0)
					out.append(VoxelShape.cube(at + (x * cos(turn) + UP * sin(turn)) * w * minf(1.0, i / 4.0 + 0.2), 0.13, ROCK[(i + j) % 4], 0.12, 0.2, 0.8))
		Glass._shadow(c, out, b, 0.9)
