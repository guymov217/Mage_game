extends RefCounted
## The wrist-sized marks are two rows of inset, alternating rivets.
## A serrated face uses upright, hooked teeth with visible shadow gaps.
const UP := Vector3.UP
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")
const BLUE := Color("263354")
const STEEL := Color("789ab4")
const LIP := Color("edfdff")
const RED := Color("e74933")
const BRASS := Color("f3bf52")
const SILVER := [BLUE, STEEL, LIP, BRASS]


static func contact() -> Dictionary:
	return {"kind":"plaster", "colors":[STEEL, LIP, BRASS], "cold":[BLUE, STEEL], "size":0.056, "fill":0.079,
		"emit":0.61, "climb_s":0.14, "burn_s":0.14, "linger_s":0.49, "top":0.86}


static func link(out: Array, at: Vector3, x: Vector3, y: Vector3, r: float, over: bool) -> void:
	for j in 8:
		var d := x * cos(TAU * j / 8) + y * sin(TAU * j / 8) * 0.76
		var color := LIP if j in [0, 1, 2] else (STEEL if over else BLUE)
		out.append(VoxelShape.cube(at + d * r, r * 0.82, color, 0.85 if j == 1 else 0.21, 1.0, 0.91))
	out.append(VoxelShape.cube(at + x * r, r * 0.81, BRASS, 0.73, 1.0, 0.84))


static func sweep(out: Array, a: Vector3, d: Vector3, span: float, turn: float, t: float) -> void:
	var x := Edge.edge(d, turn)
	var y := d.cross(x)
	for i in range(-9, 10):
		var f := i / 9.0
		var p := a + x * f * span - d * f * f * span * 0.56
		out.append(VoxelShape.cube(p, 0.133 * span, LIP, 0.96, 1.0, 0.84))
		out.append(VoxelShape.cube(p - d * 0.118 * span, 0.152 * span, BRASS if absf(f) < 0.71 else STEEL, 0.62))
		if i % 4 == 0:
			var l := x.rotated(d, t + f * 0.62)
			link(out, p - d * 0.346 * span, l, y.rotated(d, t + f * 0.62), 0.147 * span, true)


static func flying(t: float, speed: float, still: bool, turn: float, half: float) -> Array:
	var out := []
	var roll := 0.0 if still else t * 7.2
	sweep(out, Vector3.ZERO, Vector3.FORWARD, half * 1.79, turn, roll)
	for j in 8:
		var a := Vector3.BACK * (0.163 + j * minf(speed * 0.0038, 0.104))
		var d := Vector3.RIGHT.rotated(Vector3.FORWARD, j * 0.57 + roll)
		out.append(VoxelShape.cube(a + d * half, 0.059 - j * 0.005, LIP if j % 3 else BRASS, 0.78))
	return out


static func stitched(c: Node, out: Array) -> void:
	var t := 0.0 if c.quiet else float(c.age)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var dir: Vector3 = c.saw.dir
		var x := Edge.edge(dir, 0.0)
		for i in 39:
			var point := a.lerp(b, (i + fposmod(t * 5.12, 1.0)) / 39.0)
			if i % 3 == 0:
				link(out, point, x.rotated(dir, 0.24 * i), dir, 0.096, i % 2 == 0)
			else:
				out.append(VoxelShape.cube(point, 0.087, LIP if i % 2 else BRASS, 0.82))
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP)
	for q: Dictionary in c.stuck:
		if is_instance_valid(q.b):
			sweep(out, q.b.to_global(q.a), (q.b.global_basis * q.d).normalized(), 0.35, 0.0, 0.0)
	for a: Vector3 in c.posts:
		var rise := clampf(float(c.age) / float(c.cfg.arm_s), 0.0, 1.0)
		var h := float(c.cfg.wall_high_m) * lerpf(0.12, 1.0, rise)
		Etch.line(out, a, a + UP * h, 0.093, BLUE)
		for i in 5:
			var at := a + UP * (i + 0.61) * h / 5
			link(out, at + z * 0.096, x.rotated(UP, sin(t + i * 0.45) * 0.42), UP, 0.208, i % 2 == 0)
			if i == 3 and rise >= 1.0:
				sweep(out, at + z * 0.29, z, 0.28, -0.39, t * 0.4)
	if c.fan.is_finite():
		var u := minf(1.0, float(c.age) / float(c.cfg.ring_s))
		for i in 11:
			var d := z.rotated(UP, TAU * i / 11.0 + t * 1.46)
			var p: Vector3 = c.fan + d * float(c.spec.radius_m) * u - UP * 0.49
			sweep(out, p, d, 0.37, -0.51, t)
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.05
		for j in 5:
			var d := z.rotated(UP, TAU * j / 5.0)
			link(out, at + d * 0.39, d, d.cross(UP), 0.216, true)
			Etch.line(out, at + d * 0.63, at + d * 0.811, 0.061, BRASS)
	if c.hunt.is_finite():
		var a: Vector3 = c.hunt
		var h := float(c.cfg.rise_m) * clampf(float(c.age) / float(c.cfg.hunt_s), 0.0, 1.0)
		for i in 7:
			link(out, a + UP * i * h / 7.0, x.rotated(UP, i * 0.88), UP, 0.137, true)
		sweep(out, a + UP * h, z, 0.54, 0.0, t * 2.0)
	for q: Dictionary in c.stitches:
		if not is_instance_valid(q.p):
			continue
		var e: Vector3 = q.p.global_basis * q.edge
		var n: Vector3 = q.p.global_basis * q.out
		var l := n.cross(e).normalized()
		var at: Vector3 = q.p.to_global(q.a) + n * 0.032
		var r := float(q.len)
		var thick := 0.023 if q.guard else 0.032
		Etch.line(out, at - e * r, at + e * r, thick, BRASS if q.guard else RED)
		for i in 7:
			var p := at + e * r * (i / 3.0 - 1.0)
			link(out, p + l * 0.028, e, l, thick, i % 2 == 0)
			link(out, p - l * 0.028, e, l, thick, i % 2 == 1)


static func tooth(out: Array, root: Vector3, normal: Vector3, side: Vector3, span: float) -> void:
	for i in 5:
		var a := root + normal * (i * 0.242 * span) + side * (i * i * 0.013 * span)
		out.append(VoxelShape.cube(a, span * (0.41 - 0.049 * i), STEEL if i < 3 else LIP, 0.47, 1.0, 0.94))
		if i < 3:
			out.append(VoxelShape.cube(a - side * span * 0.295, span * 0.283, BLUE, 0.23))
	out.append(VoxelShape.cube(root + side * span * 0.26, span * 0.26, BRASS, 0.65))


static func ridge(out: Array, a: Vector3, n: Vector3, x: Vector3, y: Vector3, w: float, h: float, span: float, t: float) -> void:
	var cols := clampi(roundi(w / 0.245), 2, 10)
	var rows := clampi(roundi(h / 0.311), 1, 7)
	for j in rows:
		var mid := a + y * (j + 0.5 - rows * 0.5) * (h / rows)
		Etch.line(out, mid - x * w * 0.5, mid + x * w * 0.5, 0.106, BLUE)
		for i in cols:
			var at := mid + x * (i + 0.5 - cols * 0.5) * (w / cols)
			tooth(out, at, n, x if j % 2 == 0 else -x, span * (1.0 + 0.072 * sin(i * 0.66 + j + t)))
