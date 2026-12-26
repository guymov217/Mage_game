extends RefCounted
## Brass spinning tops. An inlaid lilac crescent, a rose spindle with
## a pale pinpoint, and a thread of stationary red jewels left behind.
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const UP := Vector3.UP
const BRASS := Color("c47e35")
const LILAC := Color("cca8ff")
const MAUVE := Color("7141ab")
const ROSE := Color("b0163f")
const GLINT := Color("ffb5bd")


static func _tooth(out: Array, pos: Vector3, dir: Vector3, turn: float, r: float, t: float, n := 6) -> void:
	var side := Edge.edge(dir, turn)
	var step := r / n
	for i in range(-n, n + 1):
		var u := float(i) / n
		var reach := 1.0 - u * u
		var tip := pos + (side * u + dir * (reach * 0.72 - 0.41)) * r
		var shine := pow(maxf(0.0, cos(t * 23.0 - u * 4.9)), 6.0)
		out.append(VoxelShape.cube(tip, step * 1.33, LILAC.lerp(Edge.HOT, shine), 1.6 + shine))
		if absf(u) < 0.91:
			out.append(VoxelShape.cube(tip - dir * step, step * (1.0 + 0.63 * reach), Edge.GOLD, 0.73))
		if absf(u) < 0.58:
			out.append(VoxelShape.cube(tip - dir * step * 2.05, step, BRASS, 0.26))
	var stone := pos - dir * r * 0.15
	out.append(VoxelShape.cube(stone, 0.27 * r, ROSE, 0.33))
	out.append(VoxelShape.cube(stone + side * 0.085 * r + UP * 0.13 * r, 0.095 * r, GLINT, 1.85))


static func flying(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	var dir := Vector3.FORWARD
	var e := Edge.edge(dir, turn)
	_tooth(out, Vector3.ZERO, dir, turn, half_m * 1.78, t, 9)
	for i in 17:
		var u := fposmod(i / 17.0 + t * 3.22, 1.0)
		var radial := e.rotated(dir, t * 7.0 + u * TAU * 1.53)
		var a := radial * half_m * (1.41 - u) - dir * (0.07 + u * 0.77)
		out.append(VoxelShape.cube(a, half_m * 0.31 * (1.0 - u), LILAC if i % 3 else Edge.GOLD, 1.12))
	return out


static func _spindle(out: Array, p: Vector3, r: float, t: float, axis := Vector3.UP) -> void:
	var right := Vector3.RIGHT.slide(axis)
	if right.is_zero_approx():
		right = Vector3.FORWARD
	right = right.normalized()
	for i in range(-4, 4):
		var a := p + axis * r * i * 0.27
		out.append(VoxelShape.cube(a, r * (0.53 if i == 0 else 0.27), ROSE if i == 0 else BRASS, 0.43))
	for i in 3:
		var d := right.rotated(axis, TAU * i / 3.0 + t * 6.7)
		for j in 5:
			var u := j / 4.0
			var tip := p + r * (d.rotated(axis, -0.82 * u) * (0.29 + 0.86 * u) - axis * 0.45 * (1.0 - u))
			out.append(VoxelShape.cube(tip, r * (0.34 - 0.08 * u), Edge.GOLD if j < 3 else LILAC, 0.62 + u))
	out.append(VoxelShape.cube(p - axis * r * 1.14, r * 0.24, Edge.HOT, 1.8))


static func _field(c: Node, out: Array, t: float, flat: Vector3) -> void:
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.077), 1, 210)
		var side := Edge.edge(c.saw.dir, 0.0)
		for i in n:
			var u := (i + fposmod(t * 42.0, 1.0)) / n
			var p := a.lerp(b, u)
			var d := side.rotated(c.saw.dir, u * 37.0 - t * 7.4)
			out.append(VoxelShape.cube(p + d * 0.05, 0.054, LILAC, 1.34))
			if i % 7 == 3:
				_tooth(out, p, c.saw.dir, u * 37.0 - t * 7.4, 0.145, t, 3)
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		var h := float(c.cfg.wall_high_m)
		for j in 17:
			var u := j / 16.0
			var d := flat.rotated(UP, t * 4.3 + i + u * TAU)
			var spot := base + UP * h * u
			out.append(VoxelShape.cube(spot + d * 0.07, 0.062, MAUVE.lerp(LILAC, u), 1.15))
		for j in 3:
			var u := fposmod(t * 0.69 + i * 0.18 + j / 3.0, 1.0)
			var d := flat.rotated(UP, t * 4.3 + i + u * TAU)
			_tooth(out, base + UP * (0.13 + h * u) + d * 0.16, d, -PI / 6.0, 0.29, t, 5)
		_spindle(out, base + UP * 0.21, 0.157, t + i)
	if c.fan.is_finite():
		var r := float(c.spec.radius_m) * minf(1.0, t / float(c.cfg.ring_s))
		for i in 15:
			var d := flat.rotated(UP, i * TAU / 15.0 + 4.2 * t)
			_tooth(out, c.fan + d * r, d, -PI / 6.0, 0.12 + 0.15 * r, t, 6)
	if not c.trap.is_empty():
		var ready := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
		_spindle(out, c.trap.at + UP * 0.25, 0.18, t, Vector3.DOWN)
		for i in 5:
			var d := flat.rotated(UP, TAU * i / 5.0)
			for j in 9:
				var u := j / 8.0
				var vane := d.rotated(UP, u * 0.69)
				var p: Vector3 = c.trap.at + vane * float(c.trap.r) * (0.19 + u * 0.72)
				out.append(VoxelShape.cube(p + UP * 0.045, 0.092, BRASS.lerp(Edge.GOLD, u), 0.36 + ready * u))
				if j == 8:
					_tooth(out, p + UP * 0.14, -vane, -PI / 6.0 + ready * 0.35, 0.245, t)
	if c.hunt.is_finite():
		var u := minf(1.0, t / float(c.cfg.hunt_s))
		var p: Vector3 = c.hunt + UP * float(c.cfg.rise_m) * u
		_spindle(out, p, 0.23, t)
		for i in 2:
			var d := flat.rotated(UP, t * TAU / float(c.cfg.orbit_s) + i * PI)
			_tooth(out, p + d * 0.37, d, -PI / 6.0, 0.26, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var arm: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(arm) and not arm.severed and not arm.missing:
				_spindle(out, arm.global_position, 0.15, t, arm.global_basis.y)
				_tooth(out, arm.global_position, arm.global_basis.y, 5.0 * t, 0.19, t)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	_field(c, out, t, c.flat_aim())
	for stuck: Dictionary in c.stuck:
		if is_instance_valid(stuck.b):
			_tooth(out, stuck.b.to_global(stuck.a), stuck.b.global_basis * stuck.d, 0.0, 0.29, t)
	for s: Dictionary in c.tops:
		var age := t - float(s.born)
		var dir: Vector3 = s.zero.rotated(UP, age * float(s.rate) * 2.35)
		var axis := UP
		if c.spec.form == "rune":
			axis = UP.rotated(c.flat_aim(), PI * minf(1.0, age * 3.85))
		_spindle(out, s.at + UP * 0.91, 0.2, age * signf(float(s.rate)), axis)
		for i in 16:
			var u := i / 16.0
			var radial := dir.rotated(UP, -signf(float(s.rate)) * u * PI * 0.87)
			var p: Vector3 = s.at + radial * (0.48 + u * 0.13) - UP * (0.33 + 0.29 * u)
			out.append(VoxelShape.cube(p, 0.071 - u * 0.043, Edge.GOLD.lerp(LILAC, u), 1.31))
		if s.orbit.is_finite():
			var flight: Vector3 = UP.cross(s.orbit - s.at).normalized() * signf(float(s.rate))
			_tooth(out, s.orbit, flight, -PI / 6.0, 0.29, t)
	for b: Dictionary in c.pearls:
		var dt := maxf(0.0, t - float(b.fall))
		var fade := clampf((float(b.end) - t) / 0.19, 0.0, 1.0)
		var p: Vector3 = b.at - UP * (4.9 * dt * dt)
		var r := fade * (0.064 + 0.017 * sin(float(b.i) * 5.71))
		out.append(VoxelShape.cube(p, r, ROSE, 0.38))
		out.append(VoxelShape.cube(p + UP * r * 0.44, r * 0.58, GLINT, 1.19))


static func glows(c: Node) -> Array:
	var out := []
	for s: Dictionary in c.tops:
		if out.size() < 3:
			out.append({"at": s.at + UP * 0.16, "e": 1.64, "c": LILAC, "r": 2.05})
	if out.is_empty():
		if not c.posts.is_empty():
			out.append({"at": c.posts[c.posts.size() >> 1] + UP, "e": 1.9, "c": LILAC, "r": 2.85})
		elif c.hunt.is_finite():
			out.append({"at": c.hunt + UP, "e": 1.4, "c": Edge.GOLD, "r": 1.48})
	return out
