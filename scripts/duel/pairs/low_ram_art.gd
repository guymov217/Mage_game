extends RefCounted
const UP := Vector3.UP
const IRON := [Color("364255"), Color("9fb3c8"), Color("e3edfa")]
const FOAM := [Color("408d87"), Color("89fdcf"), Color("ecfff8")]
const EARTH := [Color("3c3027"), Color("907356"), Color("d1c3a6")]


static func print_of() -> Dictionary:
	return {"kind": "plaster", "colors": IRON, "cold": FOAM, "fill": 0.126, "size": 0.056, "top": 0.43,
		"climb_s": 0.12, "burn_s": 0.19, "linger_s": 0.45, "emit": 0.58}


static func _ram(out: Array, a: Vector3, d: Vector3, scale_: float, t: float, gust := true) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var high := side.cross(d)
	var s := 0.063 * scale_
	for x in range(-2, 3):
		for y in range(-2, 3):
			var corners := absi(x) + absi(y)
			if corners >= 4:
				continue
			var head := a + (side * x + high * y + d * (2.4 - 0.5 * corners)) * s
			var rim := corners == 3
			out.append(VoxelShape.cube(head, s * 1.04, IRON[2] if rim else IRON[1], 0.41, 0.9, 0.87))
			if corners >= 2:
				out.append(VoxelShape.cube(head - d * s * 1.03, s, IRON[0], 0.29))
				out.append(VoxelShape.cube(head - d * s * 2.06, s, FOAM[1] if gust else IRON[1], 0.88))
	if gust:
		for j in 4:
			var arm := side.rotated(d, PI * (j * 0.5 + 0.25) + t * 1.31)
			for i in 6:
				var u := fposmod(i / 6.0 + t * 2.9, 1.0)
				var p := a + arm * s * (1.6 + u * 2.62) - d * s * (1.66 + u * 8.9)
				out.append(VoxelShape.cube(p, s * (1.0 - u * 0.61), FOAM[2 if i == 0 else 1], 1.04))


static func jet(t: float, _speed: float) -> Array:
	var out := []
	_ram(out, Vector3.ZERO, Vector3.FORWARD, 1.11, t)
	return out


static func _stroke(out: Array, a: Vector3, b: Vector3, d: Vector3, t: float, age: float, wet: bool) -> void:
	var side := d.cross(UP).normalized()
	for j: int in [-1, 1]:
		for i in 4:
			var p := a.lerp(b, float(i) * 0.25) + side * 0.14 * j + UP * 0.022
			out.append(VoxelShape.cube(p, maxf(0.012, 0.089 - age * 0.051), EARTH[0], 0.057))
			if age < 0.48:
				var fleck := p + UP * sin(6.1 * age) * (0.12 + 0.067 * i) + side * j * age * (0.29 + i * 0.17) - d * age * 0.53
				var shade: Color = FOAM[1] if wet else EARTH[1 + i % 2]
				out.append(VoxelShape.cube(fleck, 0.049 + 0.013 * sin(2.3 * i + 7.1 * t), shade, 0.21))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for s: Dictionary in c.slugs:
		if s.link.holds():
			_ram(out, s.link.at(), -s.link.out(), 0.68, t, false)
	for q: Dictionary in c.rack:
		var a: Vector3 = q.at
		_ram(out, a + UP * 0.073 * sin(t * 4.3 + a.z), flat, 1.18, t)
		for i in 12:
			out.append(VoxelShape.cube(q.foot + UP * (0.11 + i * 0.064), 0.074, IRON[i % 2], 0.24))
			out.append(VoxelShape.cube(q.foot + flat * 0.086 * i + UP * 0.053, 0.084, FOAM[1], 0.87))
	if not c.fist.is_empty():
		var a: Vector3 = c.fist.at
		var lean := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
		_ram(out, a - flat * 0.32 * (1.0 - lean), flat, 2.54, t)
		for j: int in [-1, 1]:
			for i in 15:
				var p := c.fist.foot as Vector3
				p += side * j * 0.43 + flat * (i - 6) * 0.123 + UP * 0.074
				out.append(VoxelShape.cube(p, 0.121, IRON[0] if i % 3 else FOAM[1], 0.45))
	if not c.trap.is_empty():
		_ram(out, c.trap.at + UP * 0.13, side, 0.92, t)
		for j: int in [-1, 1]:
			for i in 8:
				var p: Vector3 = c.trap.at + side * (0.81 - i * 0.091) + flat * i * j * 0.084 + UP * 0.065
				out.append(VoxelShape.cube(p, 0.108, FOAM[1], 1.03))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for j: int in [-1, 1]:
			_ram(out, c.source.torso.global_position + side * 0.37 * j + UP * 0.07, flat, 0.78, t)
	if not c.ray.is_empty():
		var n := clampi(ceili(c.ray.from.distance_to(c.ray.to) * 3.5), 1, 60)
		for i in n:
			var a: Vector3 = c.ray.from.lerp(c.ray.to, (i + fposmod(11.0 * t, 1.0)) / n)
			if i % 4 == 1:
				_ram(out, a, c.ray.dir, 0.57, t)
			else:
				out.append(VoxelShape.cube(a, 0.074, FOAM[1], 0.97))
	for q: Dictionary in c.tracks:
		_stroke(out, q.a, q.b, q.a.direction_to(q.b), t, t - float(q.t), q.wet)
	for q: Dictionary in c.blasts:
		var fade := clampf((t - float(q.t)) / 0.38, 0.0, 1.0)
		for j in 9:
			var d: Vector3 = q.d.rotated(UP, (j - 4) * 0.16)
			for i in 5:
				var p: Vector3 = q.at + d * (0.21 + 2.01 * fade - i * 0.069)
				p.y -= minf(0.84, p.y * 0.84) * fade
				out.append(VoxelShape.cube(p, 0.102 - 0.074 * fade, FOAM[i % 3], 0.95))
