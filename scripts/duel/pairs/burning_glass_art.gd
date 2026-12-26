extends RefCounted
## Hard, nearly white needle. Smoke belongs to the cloth, not the ray.
## Follow the surface normal so a turning robe carries its burning seam.
const UP := Vector3.UP
const HOT := Color("fffbe0")
const GOLD := Color("ffce52")
const AMBER := Color("fb6418")
const OXIDE := Color("a52d12")
const COAL := Color("492418")
const SMOKE := Color("71645d")
const MIST := Color("b8aea5")
const COPPER := Color("af612b")


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [GOLD, HOT], "cold": [COAL, OXIDE], "emit": 0.88,
		"size": 0.037, "fill": 0.041, "climb_s": 0.08, "burn_s": 0.041, "linger_s": 0.28, "top": 0.58}


static func _needle(out: Array, a: Vector3, b: Vector3, power: float) -> void:
	var dist := a.distance_to(b)
	if dist < 0.04:
		return
	var d := a.direction_to(b)
	var n := clampi(ceili(dist / 0.057), 2, 196)
	var side := d.cross(UP)
	var width := 0.027 + power * 0.04
	for i in n:
		var p := a.lerp(b, i / float(n))
		out.append(VoxelShape.cube(p, width, HOT, 1.1))
		if i % 3 == 1:
			out.append(VoxelShape.cube(p + side * (0.051 if i % 2 else -0.051), width * 0.61, GOLD, 0.82))
	for i in 5:
		out.append(VoxelShape.cube(b + side * (i - 2) * 0.047, width, GOLD, 1.1))
		out.append(VoxelShape.cube(b + UP * (i - 2) * 0.044, width, HOT, 0.96))


static func _ember(out: Array, e: Dictionary, age: float) -> void:
	var t := age - float(e.born)
	var n: Vector3 = e.n
	var p: Vector3 = e.at + n * 0.035
	var side := n.cross(UP).normalized() if absf(n.y) < 0.95 else Vector3.RIGHT
	var r := float(e.radius)
	if t < 0.28:
		out.append(VoxelShape.cube(p, 0.053, HOT, 1.12))
	for i in 21:
		var d := side.rotated(n, TAU * i / 21.0)
		var at := p + d * (r * (1.0 + 0.068 * sin(i * 13.1)))
		var live := sin(i * 2.4 + age * 7.6)
		var col := AMBER if live < 0.66 else GOLD
		out.append(VoxelShape.cube(at, 0.021 + r * 0.22, col, 0.83 + live * 0.21))
		if i % 3 == 0:
			out.append(VoxelShape.cube(at + d * 0.033, 0.023, COAL, 0.04))
		if e.lit and i % 2:
			var u := fposmod(t * 2.62 + i * 0.376, 1.0)
			var end := at + (UP + n * 0.31) * u * 0.214 + side * sin(u * 5.0 + i) * 0.024
			for j in 4:
				out.append(VoxelShape.cube(at.lerp(end, j * 0.33), 0.055 - j * 0.009, GOLD if j == 0 else AMBER, 1.07))
	# A single winding thread before ignition. A brushed-out point loses it.
	for i in 10:
		var u := fposmod(t * 1.78 + i * 0.1, 1.0)
		if u > t * 1.78:
			continue
		var drift := n * u * 0.18 + side * (u * sin(u * 7.0 - age * 3.5) * 0.081)
		var at := p + UP * (u * 0.56 + r) + drift
		out.append(VoxelShape.cube(at, (0.036 + u * 0.052) * (1.0 - u * 0.64), SMOKE if i % 3 else MIST, 0.0))


static func _lens(out: Array, at: Vector3, aim: Vector3, spin: float) -> void:
	var across := aim.cross(UP).normalized()
	for i in 48:
		var d := across.rotated(aim, TAU * i / 48.0)
		out.append(VoxelShape.cube(at + d * 0.44, 0.069, COPPER, 0.15, 1.0, 0.89))
		out.append(VoxelShape.cube(at + d * 0.382, 0.05, HOT if (i + floori(spin * 12.0)) % 8 < 2 else GOLD, 0.84))
		if i % 6 == 0:
			for j in 4:
				out.append(VoxelShape.cube(at + d * (0.49 + j * 0.054), 0.064 - j * 0.012, GOLD, 0.53))
		if i % 4 == 0:
			out.append(VoxelShape.cube(at + d * (0.19 + 0.091 * cos(spin * 3.41)), 0.059, HOT, 0.73))
	out.append(VoxelShape.cube(at, 0.16, HOT, 1.01))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for ray: Dictionary in c.rays:
		var fade := clampf(1.0 - (t - float(ray.born)) / float(c.cfg.delay_s), 0.0, 1.0)
		_needle(out, ray.a, ray.b, fade * sqrt(float(ray.k)))
	for e: Dictionary in c.seeds:
		_ember(out, e, t)
	var aim: Vector3 = c.flat_aim()
	if c.lens.is_finite():
		_lens(out, c.lens, aim, t)
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		if c.ring_at.is_finite():
			var side := base.direction_to(c.ring_at)
			for j in range(-3, 4):
				var p := base + side * (0.17 * j)
				_needle(out, p + UP * 0.043, p + UP * (0.091 + 0.25 * (1.0 - absf(j / 4.0))), 0.44)
		else:
			var h := float(c.cfg.wall_high_m)
			var eye := base + UP * (0.5 * h + sin(t * 3.7 + i) * 0.55)
			_needle(out, base, base + UP * h, 0.38)
			if i > 0 and base.distance_to(c.posts[i - 1]) < 1.17:
				_needle(out, eye, c.posts[i - 1] + UP * (0.5 * h + sin(t * 3.7 + i - 1) * 0.55), 0.28)
			out.append(VoxelShape.cube(eye, 0.149, GOLD, 0.84))
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.083
		for i in 8:
			var d := aim.rotated(UP, i * TAU / 8.0)
			_needle(out, at, at + d * float(c.trap.r) * (0.76 if i % 2 else 0.44), 0.31)
		out.append(VoxelShape.cube(at, 0.143, AMBER, 1.12))
	if c.coat > 0.0 and is_instance_valid(c.ev.caster):
		var tip: Vector3 = c.ev.caster.tip()
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP, i * TAU / 12.0)
			out.append(VoxelShape.cube(tip + d * (0.13 + 0.019 * sin(t * 6.2)), 0.051, AMBER, 0.9))
		out.append(VoxelShape.cube(tip, 0.113, HOT, 1.03))
