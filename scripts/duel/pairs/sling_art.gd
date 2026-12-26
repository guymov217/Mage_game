extends RefCounted
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const INK := Color("ab52ff")
const WHITE := Color("fffaec")
const GOLD := Color("ffd632")
const ONYX := Color("271942")
const RIM := Color("f0c4ff")
const UP := Vector3.UP


static func _strand(out: Array, a: Vector3, b: Vector3, w: float, col: Color, e: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / (w * 0.85)), 1, 19)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, float(i) / n), w, col, e))


static func _fork(out: Array, a: Vector3, b: Vector3, w: float, t: float) -> void:
	if a.distance_to(b) < 0.02:
		return
	var frame := SolidPieces.basis_fwd(a.direction_to(b))
	var n := clampi(ceili(a.distance_to(b) * 3.7), 4, 57)
	var prev := a
	for i in range(1, n + 1):
		var u := float(i) / n
		var seed := i * 2.11 + floorf(t * 27.0)
		var offset := (frame.x * cos(seed) + frame.y * sin(seed * 1.76)) * minf(a.distance_to(b) * 0.1, 0.14) * sin(u * PI)
		var tip := a.lerp(b, u) + offset
		_strand(out, prev, tip, w, GOLD, 1.39)
		if i % 3 == 2:
			_strand(out, tip, tip - frame.z * 0.12 + offset * 1.46, w * 0.68, WHITE, 1.23)
		prev = tip


## The outline of the clasp stays with the ankle. Three ribbons are
## samples of that actual ankle's path, including when a wall interrupts.
static func _echo(out: Array, path: Array, fade: float) -> void:
	for i in range(1, path.size()):
		var k := float(i) / path.size()
		var w := (0.051 + k * 0.076) * fade
		_strand(out, path[i - 1], path[i], w, INK, 0.83 * fade)
		var offset := UP * (0.14 - 0.038 * k) * fade
		_strand(out, path[i - 1] + offset, path[i] + offset, 0.56 * w, RIM, 1.15 * fade)
		_strand(out, path[i - 1] - offset, path[i] - offset, 0.69 * w, ONYX, 0.23)


static func _hook(out: Array, at: Vector3, x: Vector3, y: Vector3, s: float, t: float) -> void:
	var prev := at - x * s * 0.38
	var pivot := at + y * 0.47 * s
	_strand(out, at, pivot, s * 0.17, ONYX, 0.13)
	_strand(out, pivot, prev, s * 0.084, INK, 0.63)
	for j in range(1, 14):
		var theta := j * 0.35
		var q := at + (x * (-0.38 * cos(theta)) + y * (0.53 * sin(theta))) * s
		_strand(out, prev, q, s * 0.086, INK if j < 11 else GOLD, 0.94)
		var turn := theta + t * 5.3
		if cos(turn) > 0.43:
			_strand(out, prev + y * 0.081 * s, q + y * 0.081 * s, 0.052 * s, RIM, 1.11)
		prev = q
	out.append(VoxelShape.cube(at, s * 0.17, GOLD, 1.32))


static func paint(c: Node, out: Array) -> void:
	var front: Vector3 = c.flat_aim()
	var side: Vector3 = front.cross(UP) * c.turn
	var t: float = c.age
	for arc: Dictionary in c.arcs:
		var life := 1.0 - clampf((t - arc.born) / c.cfg.flash_s, 0.0, 1.0)
		_fork(out, arc.a, arc.b, 0.038 + 0.041 * life, t)
	for q: Dictionary in c.swings:
		if not is_instance_valid(q.p):
			continue
		var bone: Vector3 = q.p.global_basis.y
		var pos: Vector3 = q.p.global_position
		var u := clampf((t - q.born) / q.span, 0.0, 1.0)
		var frame := Hand.round_limb(pos, bone, -front, 0.109, 0.68)
		_echo(out, q.trail, 1.0)
		Hand.far_cubes(out, frame, 0.68, minf(1.0, u * 4.1), 1.17, c.turn < 0.0)
		var needle: Vector3 = q.dir.rotated(UP, q.angle * (1.0 - u))
		_fork(out, pos, pos + UP * 0.21 + needle * 0.36, 0.045, t)
	for q: Dictionary in c.trails:
		_echo(out, q.path, maxf(0.12, 1.0 - (t - q.born) / c.cfg.trail_s))
	var prev := Vector3.INF
	for base: Vector3 in c.poles:
		var s := (1.46 if c.spec.form == "raise" else 0.83) * clampf(t / c.cfg.arm_s, 0.05, 1.0)
		var a := base + UP * (0.25 + 0.82 * s)
		_strand(out, base, a, 0.125, ONYX, 0.22)
		_hook(out, a, side, UP, s, t)
		if prev.is_finite():
			_fork(out, prev, a, 0.045, t)
		prev = a
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.089
		_hook(out, at, side, front, 1.63, t)
		Hand.far_cubes(out, Hand.facing(at + UP * 0.19, side), 0.47, 0.42 + 0.25 * sin(t * 4.0))
	if c.coat > 0.0 and is_instance_valid(c.source):
		var a: Vector3 = c.source.torso.global_position
		for i in 2:
			var d := front.rotated(UP, PI * i + t * 3.0 * c.turn)
			Hand.far_cubes(out, Hand.facing(a + d * 0.48, d.cross(UP)), 0.39, 0.46, 0.82, i == 1)
