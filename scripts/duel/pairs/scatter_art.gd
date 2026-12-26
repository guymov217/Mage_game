extends RefCounted
## Yellow filaments and split white vanes. Only the actual landing carries
## mint streaks, so a player can tell where the blast can throw them.
const UP := Vector3.UP
const GOLD := Color("ffd03b")
const WHITE := Color("f7ffed")
const INK := Color("62ffd0")
const TEAL := Color("176d77")
const SHADE := Color("143544")


static func _line(out: Array, a: Vector3, b: Vector3, w: float, col: Color, glow: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / (w * 0.89)), 1, 26)
	for j in n:
		out.append(VoxelShape.cube(a.lerp(b, float(j) / n), w, col, glow))


static func _jag(out: Array, a: Vector3, b: Vector3, t: float, w: float) -> void:
	if a.distance_to(b) < 0.01:
		return
	var basis := SolidPieces.basis_fwd(a.direction_to(b))
	var last := a
	var steps := clampi(ceili(a.distance_to(b) * 3.1), 5, 55)
	for i in range(1, steps + 1):
		var u := float(i) / steps
		var kick := sin(i * 7.63 + floorf(t * 21.0) * 1.77)
		var p := a.lerp(b, u) + (basis.x * kick + basis.y * cos(i * 4.6 + kick)) * sin(PI * u) * minf(a.distance_to(b) * 0.084, 0.17)
		_line(out, last, p, w, GOLD, 1.2)
		if i % 3 == 1:
			_line(out, p, p + (basis.x * kick + basis.y * 0.51) * w * 4.0, w * 0.54, GOLD, 1.04)
		last = p


static func _plume(out: Array, q: Dictionary, u: float) -> void:
	var d: Vector3 = q.d
	if d.is_zero_approx():
		d = UP
	var b := SolidPieces.basis_fwd(d)
	var ease := 1.0 - pow(1.0 - u, 2.0)
	for i in 11:
		var a := TAU * float(i) / 11.0 + 0.55 * u
		var radial := b.x * cos(a) + b.y * sin(a)
		var k := float(q.scale) * (1.0 if i % 2 == 0 else 0.71)
		var end: Vector3 = q.at + (d * (0.31 + ease * 1.61) + radial * (0.16 + ease * 0.88)) * k
		var tail := end - (d + radial * 0.65) * (1.0 - u) * 0.71 * k
		var size := lerpf(0.105, 0.026, u) * k
		_line(out, tail, end, size, INK, 0.89)
		_line(out, end, end - (d - radial * 0.45) * (1.0 - u) * 0.32, size * 0.89, WHITE, 1.25)


static func _fork(out: Array, root: Vector3, axis: Vector3, side: Vector3, s: float, t: float) -> void:
	var join := root + axis * 0.45 * s
	_line(out, root, join, s * 0.111, SHADE, 0.17)
	out.append(VoxelShape.cube(join, s * 0.154, GOLD, 0.95))
	for sign_ in [-1.0, 1.0]:
		var spread := side * float(sign_) * (0.28 + 0.054 * sin(t * 8.0))
		var tip := join + (axis * 0.55 + spread) * s
		_line(out, join, tip, s * 0.09, TEAL, 0.48)
		_line(out, join + axis * s * 0.16, tip + axis * s * 0.11, s * 0.062, INK, 0.93)
		_line(out, tip, tip - spread * s * 0.5, s * 0.08, GOLD, 0.88)
		_line(out, tip, tip - axis * s * 0.17, s * 0.061, WHITE, 0.89)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var front: Vector3 = c.flat_aim()
	var side := front.cross(UP)
	for q: Dictionary in c.arcs:
		_jag(out, q.a, q.b, t, lerpf(0.089, 0.036, clampf((t - q.born) / c.cfg.flash_s, 0.0, 1.0)))
	for pop: Dictionary in c.pops:
		_plume(out, pop, clampf((t - pop.born) / c.cfg.pop_s, 0.0, 1.0))
	var prev := Vector3.INF
	for foot: Vector3 in c.poles:
		var s := (1.93 if c.spec.form == "raise" else 1.23) * clampf(t / c.cfg.arm_s, 0.1, 1.0)
		_fork(out, foot, UP, side, s, t)
		if prev.is_finite():
			_jag(out, prev + UP * s, foot + UP * s, t, 0.046)
		prev = foot
	if not c.trap.is_empty():
		for i in 4:
			var d := front.rotated(UP, i * PI * 0.5)
			_fork(out, c.trap.at + UP * 0.069, d, d.cross(UP), 0.89, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 3:
			var d := front.rotated(UP, TAU * i / 3.0 + t * 2.5)
			_fork(out, c.source.torso.global_position + d * 0.38 - UP * 0.21, UP, d.cross(UP), 0.52, t)
