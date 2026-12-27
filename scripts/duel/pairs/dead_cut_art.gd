extends RefCounted
## A ribbed, ivory fish-hook with a mint filament and falling ash.
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const BONE := Color("f0f1d7")
const MINT := Color("80ffcc")
const ASH := Color("678083")
const CHAR := Color("273443")
const UP := Vector3.UP


static func hook(out: Array, at: Vector3, way: Vector3, turn: float, r: float, t: float) -> void:
	var along := Edge.edge(way, turn)
	for i in range(-7,8):
		var v := i / 7.0
		var point := at + r * (along * v + way * (0.3 - v * v * 0.68))
		var pulse := pow(0.5 + cos(v * 4.1 + t * 8.6) * 0.5, 3.0)
		out.append(VoxelShape.cube(point, r * 0.222, BONE.lerp(MINT, pulse), pulse * 1.26))
		if i % 2 == 0:
			out.append(VoxelShape.cube(point - way * r * 0.21, r * 0.19, CHAR, 0.0))
			out.append(VoxelShape.cube(point - way * r * 0.36, r * 0.14, ASH, 0.0))


static func flying(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	hook(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.7, t)
	for i in 12:
		var u := fposmod(t * 3.0 + i / 12.0, 1.0)
		out.append(VoxelShape.cube(Vector3.BACK * (0.1 + u * 0.78) + Edge.edge(Vector3.FORWARD, turn) * cos(u * 13.0) * half_m, 0.069 * (1.0-u), MINT, 0.94))
	return out


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	for s: Dictionary in c.seams:
		var p := s.p as VoxelPart
		if not is_instance_valid(p) or p.severed:
			continue
		var spread := clampf(float(s.t) * 4.3, 0.0, 1.0)
		for i in 23:
			var u := i / 22.0
			var axis := Vector3.FORWARD.rotated(UP, u * 3.7 * TAU + t * 0.45)
			var around := axis * (p.half_ext + Vector3.ONE * 0.038) + UP * p.half_ext.y * (u * 2.0 - 1.0)
			var at := p.to_global((s.a as Vector3).lerp(around, spread))
			out.append(VoxelShape.cube(at, 0.047 + 0.014 * sin(i * 2.7 + t), MINT if i % 5 == 2 else ASH, 0.95 if i % 5 == 2 else 0.11))
		for i in range(-5,6):
			var at := p.to_global(s.a + s.edge * s.len * i / 5.0 + s.out * 0.035)
			out.append(VoxelShape.cube(at, 0.042, BONE, 0.67))
	for item: Dictionary in c.stuck:
		if is_instance_valid(item.b):
			hook(out, item.b.to_global(item.a), item.b.global_basis * item.d, 0.0, 0.24, t)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.073),1,240)
		for i in n:
			var at := a.lerp(b, (i + fposmod(t * 22.0, 1.0)) / n)
			out.append(VoxelShape.cube(at, 0.073, ASH if i % 2 else MINT, 0.7))
			if i % 11 == 2:
				hook(out, at, c.saw.dir, t * 4.0 + i, 0.15, t)
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		for j in 3:
			var u := fposmod(t * 0.57 + j / 3.0 + i * 0.06, 1.0)
			hook(out, a + UP * (1.0 - u) * float(c.cfg.wall_high_m), -UP, d.signed_angle_to(Vector3.RIGHT, UP) + sin(t + i) * 0.4, 0.31, t)
	if c.fan.is_finite():
		for i in 15:
			var v := d.rotated(UP, TAU * i / 15.0)
			hook(out, c.fan - UP * 0.49 + v * float(c.spec.radius_m) * t / float(c.cfg.ring_s), v, -PI / 6.0, 0.31, t)
	if not c.trap.is_empty():
		for i in 6:
			var v := d.rotated(UP, i * TAU / 6.0)
			var at: Vector3 = c.trap.at + v * float(c.trap.r) * 0.72 + UP * 0.07
			hook(out, at, -v, -PI/6.0, 0.33, t)
			for j in 5:
				out.append(VoxelShape.cube(at - v * (j + 1) * 0.115, 0.08 - j * 0.007, ASH if j < 3 else MINT, 0.76))
	if c.hunt.is_finite():
		var tip: Vector3 = c.hunt + UP * float(c.cfg.rise_m) * minf(1.0,t/float(c.cfg.hunt_s))
		for i in 3:
			hook(out, tip - UP * 0.19 * i, d.rotated(UP,t * 5.4 + i * 1.4), -PI / 6.0, 0.39 - 0.06 * i, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side: String in ["R", "L"]:
			var arm: VoxelPart = c.source.arm[side].fore
			if is_instance_valid(arm) and not arm.severed:
				hook(out, arm.global_position, arm.global_basis.y, t * 4.0, 0.21, t)
