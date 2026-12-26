extends RefCounted
## Green lantern pods. Each splits into three curved jaws with a ruby
## hooked tip. The only red travelling along a cord is a real return pulse.
const UP := Vector3.UP
const STEM := Color("133f36")
const GREEN := Color("238758")
const LIME := Color("9bd763")
const SAP := Color("ff9873")
const RED := Color("c4194b")
const LEAVES := [GREEN, LIME, STEM, GREEN]


static func _jaws(out: Array, at: Vector3, axis: Vector3, s: float, wide: float, spin: float) -> void:
	var right := axis.cross(UP).normalized() if absf(axis.y) < 0.93 else Vector3.RIGHT
	for i in 3:
		var arm := right.rotated(axis, spin + TAU * i / 3.0)
		for k in 6:
			var u := k / 5.0
			var opening := 0.21 + 0.61 * sin(u * PI) + wide * u
			var point := at + s * (axis * (u * 1.65 - 0.6) + arm * opening)
			out.append(VoxelShape.cube(point, s * (0.62 - 0.24 * u), RED if k == 5 else LEAVES[(i + k) % 4], 0.16 if k == 5 else 0.0))
			if k == 5:
				out.append(VoxelShape.cube(point - arm * s * 0.27, s * 0.23, SAP, 0.46))
	out.append(VoxelShape.cube(at, s * 0.92, RED, 0.36))


static func pod(t: float, speed: float) -> Array:
	var out := []
	_jaws(out, Vector3.ZERO, Vector3.FORWARD, 0.21, 0.22 + 0.2 * sin(t * 12.0), t * 6.0)
	var tail := minf(0.94, 0.15 + t * speed)
	for i in 14:
		var u := i / 13.0
		var p := Vector3(sin(8.0 * u - t * 10.0) * u * 0.095, 0.22 * u * u, tail * u)
		out.append(VoxelShape.cube(p, 0.128 - u * 0.098, LEAVES[i % 4], 0.0))
		if i == 4 or i == 8:
			for j in 4:
				var side := Vector3.RIGHT.rotated(Vector3.FORWARD, t * 4.0 + i)
				out.append(VoxelShape.cube(p + (side + Vector3.BACK * 0.62) * 0.064 * j, 0.093 - j * 0.017, LIME, 0.06))
	return out


static func vine(c: Node3D, out: Array) -> void:
	var pos: PackedVector3Array = c.pos
	var n := pos.size()
	var drinking: bool = c.alive() and c.beats > 0
	var beat := 1.0 - float(c.clock) / float(c.spell.cfg.pulse_s)
	for i in range(1, n):
		var a := pos[i - 1]
		var b := pos[i]
		var steps := clampi(ceili(a.distance_to(b) / 0.082), 1, 9)
		for k in steps:
			var u := k / float(steps)
			var w := (i - 1 + u) / (n - 1.0)
			var pulse := maxf(0.0, 1.0 - absf(w - beat) * 13.0) if drinking else 0.0
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.09 + pulse * 0.088, GREEN.lerp(RED, pulse), 0.06 + pulse * 0.76))
			if pulse > 0.6:
				out.append(VoxelShape.cube(p + UP * 0.068, 0.075, SAP, 0.94))
		if i % 3 == 0:
			var side := a.direction_to(b).cross(UP).normalized() * (1.0 if i % 2 else -1.0)
			for j in 3:
				out.append(VoxelShape.cube(b + (side * 0.058 + UP * 0.038) * (1 + j), 0.086 - 0.016 * j, LIME if j == 2 else STEM, 0.03))
	if c.alive():
		var d := pos[n - 2].direction_to(pos[n - 1])
		_jaws(out, pos[n - 1], d if not d.is_zero_approx() else UP, 0.154, 0.34 * (1.0 - float(c.reach)), float(c.age) * 1.9)


static func _plant(out: Array, at: Vector3, h: float, a: float, time: float) -> void:
	var axis := Vector3.RIGHT.rotated(UP, a)
	var last := at
	var n := maxi(1, ceili(h / 0.102))
	for i in range(n + 1):
		var u := i / float(n)
		last = at + UP * u * h + axis * (sin(u * 4.3) * 0.105 + u * sin(time * 3.75 + a) * 0.05)
		out.append(VoxelShape.cube(last, 0.138 - u * 0.024, STEM if i % 2 else GREEN, 0.0))
		if i % 4 == 1:
			var leaf := axis.rotated(UP, i * 0.7)
			for j in 5:
				var p := last + leaf * j * 0.073 + UP * 0.105 * sin(j * 0.8)
				out.append(VoxelShape.cube(p, 0.114 - 0.014 * j, GREEN if j < 3 else LIME, 0.04))
			if h > 1.5:
				_jaws(out, last + leaf * 0.32, (leaf + UP).normalized(), 0.103, 0.4, a)
	_jaws(out, last, (axis * 0.5 + UP).normalized(), 0.21, 0.48 + 0.26 * sin(time * 4.5 + a), a)


static func _stem(out: Array, a: Vector3, b: Vector3, u: float) -> void:
	var n := clampi(ceili(a.distance_to(b) * u / 0.079), 2, 186)
	for i in n:
		var t := i / float(n - 1)
		var v := a.lerp(b, u * t) + UP * sin(t * PI) * u * 0.16
		out.append(VoxelShape.cube(v, 0.084, LEAVES[i % 4], 0.08))
	_jaws(out, a.lerp(b, u), a.direction_to(b) if a != b else UP, 0.122, u * 0.48, u * 2.0)


static func paint(c: Node3D, out: Array) -> void:
	var time := float(c.age)
	for s: Dictionary in c.beds:
		var h := float(s.h) * minf(1.0, time / float(c.cfg.root_s))
		_plant(out, s.at, h, int(s.n) * 2.3, time)
	if not c.trap.is_empty():
		_plant(out, c.trap.at, 0.14, 0.0, time)
		for i in 5:
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 5.0)
			for k in 6:
				var p: Vector3 = c.trap.at + dir.rotated(UP, k * 0.16) * k * 0.096
				out.append(VoxelShape.cube(p + UP * 0.04, 0.114 - k * 0.012, RED if k == 5 else GREEN, 0.1))
	for s: Dictionary in c.shoots:
		var u := clampf((time - float(s.born)) / 0.35, 0.0, 1.0)
		_stem(out, s.a, s.b, sin(PI * u))
	if not c.jet.is_empty() and not c.vines.any(func(v): return v.alive()):
		_stem(out, c.jet.from, c.jet.to, 1.0)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for p: VoxelPart in c.source.parts:
			if is_instance_valid(p) and not p.severed and p.part_name.begins_with("forearm"):
				_jaws(out, p.global_position, -p.global_basis.y.normalized(), 0.172, 0.41, time)
