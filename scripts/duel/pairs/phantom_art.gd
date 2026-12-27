extends RefCounted
## The gold edge has a second outline, displaced in the opposite
## direction. The pink twin is hollow on the body and has no blood.
const Rim := preload("res://scripts/duel/pairs/searing_art.gd")
const UP := Vector3.UP
const GILT := Color("fff096")
const PEARL := Color("fffdeb")
const ROSE := Color("c21b8e")
const PINK := Color("ff73d2")


static func edge(out: Array, at: Vector3, d: Vector3, turn: float, size: float, t: float, n := 8) -> void:
	var r := Rim.edge(d, turn)
	var up := d.cross(r)
	for i in range(-n, n + 1):
		var u := float(i) / n
		var step := size / n
		var crown := (0.31 - u * u * 0.79) * size
		var point := at + r * size * u
		out.append(VoxelShape.cube(point + d * crown, step * 1.42, GILT if i % 3 else PEARL, 1.53))
		out.append(VoxelShape.cube(point + d * (crown - step) - up * step, step * 1.11, ROSE, 0.48))
		if i % 2 == 0:
			var offset := step * (2.21 + 0.75 * sin(t * 9.0))
			out.append(VoxelShape.cube(point - d * (crown + offset) + up * offset, step * 1.17, PINK, 1.42))


static func flight(t: float, speed: float, turn: float, half: float) -> Array:
	var out := []
	edge(out, Vector3.ZERO, Vector3.FORWARD, turn, half * 1.65, t, 11)
	for i in 12:
		var u := (i + 1.0) / 12.0
		var r := Rim.edge(Vector3.FORWARD, turn)
		var p := Vector3.BACK * minf(0.88, t * speed) * u + r * half * (0.68 + u * 0.86)
		out.append(VoxelShape.cube(p, 0.051 - u * 0.024, PEARL, 0.95))
		out.append(VoxelShape.cube(p - r * half * (1.36 + u * 1.72), 0.057 - u * 0.027, PINK, 0.99))
	return out


static func _mark(out: Array, g: Dictionary, t: float) -> void:
	if not is_instance_valid(g.real) or not is_instance_valid(g.mirror):
		return
	var a: Vector3 = g.real.to_global(g.here)
	var b: Vector3 = g.mirror.to_global(g.there)
	var d := a.direction_to(b)
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for i in 11:
		var u := float(i) / 10.0
		var p := a.lerp(b, u) + side * sin(u * PI) * 0.21 + UP * sin(u * PI) * 0.17
		var hot := (i + int(t * 18.0)) % 5 == 0
		out.append(VoxelShape.cube(p, 0.055 if hot else 0.033, PEARL if hot else PINK, 1.26))
	for i in range(-5,6):
		var u := i / 5.0
		var p := b + UP * u * 0.176 + side * u * 0.13
		var k := (1.0 - u * u) * 0.046
		out.append(VoxelShape.cube(p + d * k, 0.041, PINK, 1.5))
		out.append(VoxelShape.cube(p - d * k, 0.036, PEARL if i % 4 else ROSE, 0.89))
	for j in 4:
		var v := side.rotated(UP, j * PI * 0.5 + t * 8.7)
		out.append(VoxelShape.cube(b + v * 0.145, 0.046, PINK, 0.98))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var r := d.cross(UP)
	for lodged: Dictionary in c.stuck:
		if is_instance_valid(lodged.b):
			var way: Vector3 = lodged.b.global_basis * lodged.d
			edge(out, lodged.b.to_global(lodged.a) - way * 0.05, way, 0.0, 0.26, t)
	if not c.saw.is_empty():
		for i in 19:
			var mid: Vector3 = c.saw.from.lerp(c.saw.to, fposmod(t * 2.91 + i / 19.0, 1.0))
			edge(out, mid, c.saw.dir, sin(t * 14.0) * 0.6, 0.14, t, 4)
	for foot: Vector3 in c.posts:
		for j in 3:
			var mid := foot + UP * fposmod(t * 0.98 + j / 3.0, 1.0) * float(c.cfg.wall_high_m)
			edge(out, mid, UP, j + t * 4.6, 0.35, t, 6)
		for k: float in [-1.0,1.0]:
			edge(out, foot + UP * 0.086 + d * 0.23 * k, -d * k, -PI / 6.0, 0.36, t)
	if c.fan.is_finite():
		var size := float(c.spec.radius_m) * minf(1.0, t / float(c.cfg.ring_s))
		for i in 14:
			var dir := d.rotated(UP, TAU * i / 14.0)
			var p: Vector3 = c.fan + dir * size - UP * 0.59
			edge(out, p, dir, -PI / 6.0, 0.18 + size * 0.103, t, 6)
	if not c.trap.is_empty():
		for side: float in [-1.0,1.0]:
			var p: Vector3 = c.trap.at + r * side * 0.34 + UP * 0.12
			edge(out, p, -r * side, -PI / 6.0, 0.78, t)
			edge(out, p + r * side * 0.245 + UP * 0.13, -r * side, -PI / 6.0, 0.53, t)
			for j in 5:
				out.append(VoxelShape.cube(p + d * (j - 2.0) * 0.113, 0.091, GILT if j % 2 else ROSE, 0.49))
	if c.hunt.is_finite():
		for side: float in [-1.0,1.0]:
			edge(out, c.hunt + r * side * 0.27 + UP * 0.86, -r * side, PI / 3.0, 0.62, t)
	if not c.circle.is_empty():
		edge(out, c.circle.at, d, t * 6.7, 0.37, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key in ["forearmL", "forearmR"]:
			var limb: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(limb) and not limb.severed:
				edge(out, limb.global_position, limb.global_basis.y, t * 4.9, 0.25, t)
	for g: Dictionary in c.ghosts:
		_mark(out, g, t - float(g.born))
