extends RefCounted
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const INK := Color("9946ff")
const WHITE := Color("fffadc")
const GOLD := Color("ffdc36")
const VELVET := Color("3d166a")
const UP := Vector3.UP


static func _wire(out: Array, a: Vector3, b: Vector3, w: float, col: Color, t := -1.0) -> void:
	var n := clampi(ceili(a.distance_to(b) / (w * 0.91)), 3, 44)
	for i in n:
		var u := float(i) / n
		var d := Vector3.ZERO
		if t >= 0.0:
			var beat := floorf(t * 24.0)
			d = Vector3(cos(i * 1.5 + beat), sin(i * 4.2 + beat), cos(beat * 3.2 + i)) * sin(u * PI) * w
		out.append(VoxelShape.cube(a.lerp(b, u) + d, w, col if i % 5 != 0 or t < 0.0 else WHITE, 1.07 if t >= 0.0 else 0.33))


static func _cage(out: Array, a: Vector3, axis: Vector3, right: Vector3, size: float, t: float) -> void:
	for k in 2:
		var side := right * (1.0 if k == 0 else -1.0)
		var end := a + axis * size
		var knee := a + (side * 0.235 + axis * 0.72) * size
		_wire(out, a, knee, 0.083 * size, VELVET)
		_wire(out, knee, end, 0.081 * size, INK)
		_wire(out, a + axis * 0.32 * size, knee, 0.049 * size, GOLD, t)
	out.append(VoxelShape.cube(a + axis * size * (0.65 + 0.11 * sin(t * 12.0)), 0.17 * size, GOLD, 1.33))


static func _coil(out: Array, a: Vector3, b: Vector3, t: float, amp: float) -> void:
	var axis := a.direction_to(b)
	if axis.is_zero_approx():
		axis = UP
	var basis := SolidPieces.basis_fwd(axis)
	for k in 2:
		var prev := a
		for i in range(1, 13):
			var u := float(i) / 12.0
			var turn := t * 12.0 + u * TAU * 1.79 + k * PI
			var at := a.lerp(b, u) + (basis.x * cos(turn) + basis.y * sin(turn)) * amp * sin(u * PI)
			_wire(out, prev, at, 0.024, GOLD, t)
			prev = at
	var spark := a.lerp(b, fposmod(t * 3.0, 1.0))
	out.append(VoxelShape.cube(spark, 0.067, WHITE, 1.35))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var front: Vector3 = c.flat_aim()
	var right := front.cross(UP)
	for q: Dictionary in c.coils:
		if (q.item and not is_instance_valid(q.w)) or (not q.item and not is_instance_valid(q.p)):
			continue
		var at: Vector3 = q.w.grip_world() if q.item else q.p.global_position
		var tip: Vector3 = q.w.tip_world() if q.item else at + UP * 0.34
		var d := at.direction_to(tip)
		if d.is_zero_approx():
			d = UP
		if not q.armed or c._lit(q):
			var u := clampf((t - q.born) / maxf(0.01, q.ready - q.born), 0.0, 1.0)
			var frame := Hand.round_limb(at, d, -front, 0.086, 0.51)
			frame.origin = (q.from as Vector3).lerp(frame.origin, 1.0 - pow(1.0 - u, 4.0))
			Hand.far_cubes(out, frame, 0.51, u, 1.09, q.side == "L")
		if q.armed:
			_coil(out, at, tip, t, 0.088)
	for arc: Dictionary in c.arcs:
		_wire(out, arc.a, arc.b, 0.065, GOLD, t)
		_wire(out, arc.a, arc.b, 0.034, WHITE, t * 0.61)
	var prev := Vector3.INF
	for base: Vector3 in c.poles:
		var rise := clampf(t / c.cfg.arm_s, 0.03, 1.0)
		var foot := base + UP * (0.26 + 0.08 * sin(t * 3.5))
		var h := rise * (1.67 if c.spec.form == "raise" else 1.22)
		_cage(out, foot, UP, right, h, t)
		if c.spec.form == "raise":
			Hand.far_cubes(out, Hand.round_limb(foot + UP * h * 0.41, UP, -front, 0.12, 0.69), 0.69, 0.81)
		if prev.is_finite():
			_wire(out, prev, foot + UP * h, 0.037, GOLD, t)
			_wire(out, prev + UP * h, foot, 0.044, INK)
		prev = foot
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.066
		for i in 3:
			var d := front.rotated(UP, i * TAU / 3.0)
			_cage(out, at, d, d.cross(UP), 0.95, t)
		out.append(VoxelShape.cube(at + UP * 0.13, 0.228, VELVET, 0.21))
		_wire(out, at + UP * 0.26, at + UP * 0.54, 0.057, GOLD, t)
	if c.coat > 0.0 and is_instance_valid(c.ev.caster):
		var wand: Weapon = c.ev.caster.held_wand()
		if is_instance_valid(wand):
			_coil(out, wand.grip_world(), wand.tip_world(), t, 0.137)
