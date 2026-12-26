extends RefCounted
## Transparent shell drawn by its rim, two curved specular dashes and
## the living stream of mint inside it. Sight through the centre stays open.
const UP := Vector3.UP
const SHELL := Color("e6d8ff")
const RIM := Color("9060ce")
const MINT := Color("80ffce")
const DARK := Color("208385")
const WHITE := Color("faffff")
const EARTH := Color("c39161")


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[MINT, DARK, SHELL], "cold":[WHITE, MINT], "size":0.047,
		"fill":0.12, "emit":0.44, "climb_s":0.105, "burn_s":0.21, "linger_s":0.44, "top":0.87}


static func _orb(out: Array, at: Vector3, d: Vector3, t: float, size: float, damp: bool) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var up := side.cross(d)
	var bottom := EARTH if damp else RIM
	for i in 34:
		var a := TAU * i / 34.0
		var edge := side * cos(a) + up * sin(a)
		var k := 1.0 + 0.064 * sin(3.0 * a + 4.5 * t)
		out.append(VoxelShape.cube(at + edge * size * k, size * 0.198, SHELL if i < 17 else bottom, 0.73))
		if i in [8, 9, 10, 11, 12, 20, 21]:
			out.append(VoxelShape.cube(at + (edge * 0.76 - d * 0.62) * size, size * 0.156, WHITE, 1.22))
	for i in 3:
		for j in 13:
			var u := j / 12.0
			var a := t * 4.92 + TAU * i / 3.0 + u * 3.7
			var p := (side * cos(a) + d * sin(a)) * (0.51 * sin(PI * u)) + up * (u - 0.5) * 1.28
			out.append(VoxelShape.cube(at + p * size, size * 0.17, DARK if i == 0 else MINT, 0.74))
	out.append(VoxelShape.cube(at, 0.36 * size, MINT, 0.91))


static func _window(out: Array, at: Vector3, d: Vector3, r: float, t: float, alpha: float) -> void:
	for i in 7:
		var base := d.rotated(UP, t * 0.73 + TAU * i / 7.0)
		for j in 10:
			var a := t * 1.91 + i * 1.93 - j * 0.087
			var n := base * cos(a) + UP * sin(a)
			var s := alpha * (0.066 - 0.0043 * j)
			out.append(VoxelShape.cube(at + n * r, s, WHITE if j == 0 else (SHELL if i % 2 else MINT), 0.72))


static func _pop(out: Array, q: Dictionary, t: float, duration: float) -> void:
	var u := clampf((t - q.born) / duration, 0.0, 1.0)
	for i in 19:
		var a := TAU * i / 19.0
		var d := Vector3(cos(a), 0.34 * sin(i * 3.8), sin(a))
		var side := d.cross(UP)
		for j in 11:
			var v := j / 10.0
			var k := maxf(0.0, 1.0 - (1.0 - u) * (1.0 - u) - v * 0.29)
			var p: Vector3 = q.at + d * float(q.r) * k + side * 0.23 * sin(PI * v) * u
			p.y += u * 0.42 * sin(PI * v + i)
			var col := SHELL if j > 5 else (EARTH if q.damp else MINT)
			out.append(VoxelShape.cube(p, (0.126 - 0.08 * v) * (1.0 - u), col, 0.73))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var aim: Vector3 = c.flat_aim()
	for q: Dictionary in c.pockets:
		var at: Vector3 = q.at
		var d: Vector3 = q.dir
		var radius := maxf(float(q.r), Tuning.f("combo.clean_air.radius_m"))
		var phase := t + float(q.n) * 0.35
		var k := clampf((float(q.ends) - t) * 4.6, 0.1, 1.0)
		var scale := (0.317 + 0.026 * sin(phase * 4.71)) * k
		if q.mode != "halo":
			_orb(out, at, d, phase, scale, q.damp)
		if q.mode == "fall":
			continue
		if q.mode == "sail":
			for i in 13:
				var u := i / 13.0
				var point := at.lerp(q.start, u * minf(1.0, 1.7 / maxf(0.01, at.distance_to(q.start))))
				var twist := UP.rotated(d, phase * 8.0 - u * TAU)
				out.append(VoxelShape.cube(point + twist * scale * 0.6, 0.075 - 0.04 * u, MINT, 0.65))
		if q.mode == "tow" and not c.ray.is_empty():
			for i in 42:
				var p := at.lerp(c.ray.from, i / 42.0)
				var twist := UP.rotated(d, t * 12.0 + i * 0.36) * 0.074
				out.append(VoxelShape.cube(p + twist, 0.055, SHELL, 0.61))
				out.append(VoxelShape.cube(p - twist, 0.043, MINT, 0.64))
		_window(out, at, aim, radius, phase, k)
		if c.spec.form == "wall":
			for i in 3:
				var u := fposmod(phase * 0.71 + i * 0.39, 1.0)
				var p := at + UP * (u * 2.1 - 1.0) + aim.cross(UP) * (0.28 * sin(u * TAU + i))
				_orb(out, p, d, phase + u, 0.135 * k, q.damp)
	for q: Dictionary in c.pops:
		_pop(out, q, t, c.cfg.flash_s)
	if not c.trap.is_empty():
		for i in 13:
			var u := i / 13.0
			var p: Vector3 = c.trap.at + UP * 0.041 + aim.rotated(UP, u * TAU * 1.44) * (0.072 + u * 0.31)
			out.append(VoxelShape.cube(p, 0.062, RIM if i % 3 else MINT, 0.16))
	if c.coat > 0.0 and t < c._breath_end and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var at: Vector3 = c.source.torso.global_position + UP * 0.49
		for i in 4:
			var u := fposmod(0.93 * t + i * 0.25, 1.0)
			var d := aim.rotated(UP, -u * TAU)
			_orb(out, at + d * 0.36 + UP * (u * 0.78 - 0.5), d, t, 0.071, false)
		if not is_inf(c._breath_end):
			_window(out, at, aim, Tuning.f("combo.clean_air.radius_m"), t, 0.75)
