extends RefCounted
## A lilac split shell with the five-fingered silhouette inside. The
## glass halves fold back to reveal the original stone in the palm.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const SILK := Color("e6d8ff")
const WHITE := Color("fff9ff")
const INK := Color("422266")
const ULTRA := Color("8440e7")
const UP := Vector3.UP


static func _frame(a: Vector3, d: Vector3) -> Transform3D:
	# The fingers point up and the underside of the palm faces the shot.
	var normal := d.slide(UP).normalized()
	if normal.is_zero_approx():
		normal = Vector3.FORWARD
	return Transform3D(Basis.looking_at(UP, -normal), a)


static func _shell(out: Array, a: Vector3, dir: Vector3, r: float, t: float, close: float, live: float) -> void:
	var side := dir.cross(UP).normalized()
	var back := a - dir * r * (0.38 + close * 0.25)
	var pulse := 0.5 + 0.5 * sin(t * 4.7)
	for i in 4:
		var quarter := i * PI * 0.5
		var tilt := dir.rotated(UP, (0.77 + 0.32 * close) * (1.0 if i % 2 else -1.0))
		for j in 12:
			var u := float(j) / 11.0
			var phi := quarter + 0.07 + u * (PI * 0.5 - 0.14)
			var edge := side * cos(phi) + UP * sin(phi)
			var glint := pow(maxf(0.0, cos(phi * 2.0 + t * 4.0)), 5.0)
			var push := r * (1.0 + close * (0.41 + sin(u * PI) * 0.29))
			var at := a + edge * push + dir * r * 0.12
			var c := INK.lerp(SILK.lerp(WHITE, glint), live)
			out.append(VoxelShape.cube(at, r * (0.164 + 0.054 * glint), c, live * (0.72 + glint)))
			if j in [0, 5, 11]:
				out.append(VoxelShape.cube(at + edge * r * 0.21, r * 0.137, SILK, 0.96 * live))
			var angle := (u - 0.5) * PI
			var rib := back + tilt * cos(angle) * r * 0.79 + UP * sin(angle) * r * 0.91
			if i < 2:
				out.append(VoxelShape.cube(rib, r * 0.189, ULTRA if j % 3 else SILK, live * (0.51 + pulse)))
	Hand.far_cubes(out, _frame(back, dir), r * 1.34, 0.14 + close * 0.84, 0.31 + live * 0.86)


static func _clutch(c: Node, m: Dictionary, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var t: float = c.age + float(m.seed) * 0.27
	var r := float(c.cfg.radius_m) * 0.74
	var a: Vector3 = m.at
	var u := 1.0 - clampf((float(m.ready) - float(c.age)) / float(c.cfg.cooldown_s), 0.0, 1.0)
	if m.mode == "coat":
		r *= 0.65
	var close := 0.0
	if m.closed:
		close = clampf(1.0 - (float(m.due) - float(c.age)) / float(c.cfg.pause_s), 0.0, 1.0)
		var point: Vector3 = m.point
		var n := clampi(ceili(a.distance_to(point) / 0.05), 2, 28)
		for i in n:
			var v := float(i) / n
			var p := a.lerp(point, v)
			out.append(VoxelShape.cube(p, 0.047, SILK if i % 3 == 0 else ULTRA, 1.18))
		a = a.lerp(point, minf(1.0, close * 3.25))
		close = minf(1.0, close * 2.88)
	else:
		a += UP * sin(t * 3.14) * 0.037
	_shell(out, a, dir, r * (0.62 + 0.38 * u), t, close, u)
	if m.mode == "follow" and u < 1.0:
		for i in 3:
			var v := float(i + 1) / 3.0
			var p := a + UP * 0.44 + dir.cross(UP) * float(i - 1) * 0.08
			out.append(VoxelShape.cube(p, 0.065, WHITE if u >= v else INK, 1.23 if u >= v else 0.3))


static func paint(c: Node, out: Array) -> void:
	var flat: Vector3 = c.flat_aim()
	for m: Dictionary in c.mitts:
		_clutch(c, m, out)
	for h: Dictionary in c.hooks:
		if is_instance_valid(h.p) and not h.p.severed:
			var part: VoxelPart = h.p
			var frame := Hand.round_limb(part.global_position, part.global_basis.y, -flat, part.half_ext.x, 0.36)
			Hand.far_cubes(out, frame, 0.36, 0.96)
	for s: Dictionary in c.dropped:
		_shell(out, s.at, flat, 0.27, float(c.age), 0.83, 0.45)
	if not c.ray.is_empty() and not c.mitts.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.mitts[0].at
		var n := clampi(ceili(a.distance_to(b) / 0.07), 1, 215)
		for i in n:
			var u := float(i) / n
			var p := a.lerp(b, u)
			var w := 0.039 + 0.021 * absf(cos(u * 19.0 + float(c.age) * 6.1))
			out.append(VoxelShape.cube(p, w, SILK if i % 3 else ULTRA, 1.31))
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.071
		var side := flat.cross(UP)
		for i in [1.0, -1.0]:
			var root := at + side * float(i) * 0.46
			for j in 4:
				var end := root + flat * (j * 0.097 - 0.15)
				for k in 6:
					var u := float(k) / 6.0
					var p := end - side * float(i) * u * 0.34 + UP * 0.14 * u * u
					out.append(VoxelShape.cube(p, 0.078 - 0.023 * u, ULTRA.lerp(SILK, u), 1.05))


static func glows(c: Node) -> Array:
	var out := []
	for m: Dictionary in c.mitts:
		if m.closed or c.open(m):
			out.append({"at": m.point if m.closed else m.at, "e": 2.26 if m.closed else 1.23, "r": 1.69, "c": SILK})
	return out
