extends RefCounted
## A hot air plume wears a lilac crown. Flames trail below a lifting
## body. Cooling the flame leaves the crown floating without a burner.
const FIRE := Color("ff742b")
const HONEY := Color("ffe9a3")
const COAL := Color("a3322b")
const SILK := Color("e6d8ff")
const VIOLET := Color("995aea")
const UP := Vector3.UP


static func _flare(out: Array, a: Vector3, d: Vector3, span: float, t: float, seed: int, n: int) -> void:
	var side := SolidPieces.basis_fwd(d).x
	var pulse := 0.79 + sin(seed * 3.1 + t * 17.0) * 0.21
	for i in n:
		var u := float(i) / n
		var sway := sin(u * 6.3 + t * 14.0 + seed) * span * u * 0.14
		var q := a + d * u * span * pulse + side * sway
		var w := span / n * (1.6 - 1.12 * u)
		out.append(VoxelShape.cube(q, w, COAL.lerp(FIRE, minf(1.0, 1.55 * u)), 0.68 + 0.7 * pulse))
		if u < 0.68:
			out.append(VoxelShape.cube(q + side * w * 0.59, w * 0.79, HONEY.lerp(FIRE, u), 1.83))


static func _crown(out: Array, a: Vector3, r: float, t: float, n: int) -> void:
	for i in n:
		var phi := TAU * i / n
		var d := Vector3.RIGHT.rotated(UP, phi + t * 1.93)
		var fold := pow(maxf(0.0, cos(5.0 * phi)), 2.0)
		var q := a + d * r * (1.0 + 0.2 * fold) + UP * r * (0.53 * fold + 0.14 * sin(t * 4.1 + phi))
		var glow := 0.5 + 0.5 * cos(phi * 2.0 - t * 4.4)
		out.append(VoxelShape.cube(q, r * TAU / n * 1.15, VIOLET.lerp(SILK, glow), 0.72 + glow))
		if fold > 0.8:
			out.append(VoxelShape.cube(q + UP * r * 0.35, r * 0.23, SILK, 1.74))


static func flight(t: float, _speed: float) -> Array:
	var out := []
	for i in 48:
		var y := -1.0 + i / 24.0
		var v := Vector3.RIGHT.rotated(UP, i * 2.4 + t * 3.0) * sqrt(maxf(0.0, 1.0 - y * y)) + UP * y
		out.append(VoxelShape.cube(v * 0.16, 0.1, FIRE if i % 3 else HONEY, 1.26))
	for i in 5:
		var at := Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 5.0) * 0.14
		_flare(out, at, Vector3.BACK, 0.63, t, i, 9)
	_crown(out, Vector3.ZERO, 0.246, t, 25)
	return out


static func _pillar(out: Array, at: Vector3, t: float, r: float, h: float, n: int) -> void:
	for i in n:
		var d := Vector3.RIGHT.rotated(UP, i * TAU / n + t * 0.97)
		_flare(out, at + d * r * 0.39, (UP + d * 0.23).normalized(), h, t, i, 15)
		for j in 7:
			var u := fposmod(j / 7.0 + t * 0.94, 1.0)
			var p := at + d.rotated(UP, u * 3.52) * (0.45 + 0.6 * u) * r + UP * u * h
			out.append(VoxelShape.cube(p, 0.043 + 0.045 * (1.0 - u), SILK if j % 3 else HONEY, 1.28))
	_crown(out, at + UP * h * 0.74, r * 0.79, t, 28)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	for s: Dictionary in c.lifts:
		if not is_instance_valid(s.f) or not is_instance_valid(s.f.torso):
			continue
		var at: Vector3 = s.f.torso.global_position
		var heat := float(s.heat)
		_crown(out, at + UP * 0.69, 0.35, t, 42)
		for i in 7:
			var d := flat.rotated(UP, i * TAU / 7.0 + t * 3.5)
			if heat > 0.0:
				_flare(out, at + d * 0.31, (d * 0.22 - UP).normalized(), 0.39 + 0.69 * heat, t, i, 11)
			var u := fposmod(t * 1.55 + i / 7.0, 1.0)
			out.append(VoxelShape.cube(at + d * 0.39 + UP * (u - 0.35), 0.056 * (1.0 - u), SILK, 1.7))
	for foot: Vector3 in c.posts:
		var flue: bool = c.spec.form == "raise"
		_pillar(out, foot, t, 0.91 if flue else 0.38, float(c.cfg.high_m) if flue else 1.87, 11 if flue else 4)
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var n := clampi(ceili(a.distance_to(b) / 0.068), 2, 260)
		var frame := SolidPieces.basis_fwd(c.ray.dir)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var phi := t * 22.0 + i * 0.44
			out.append(VoxelShape.cube(p, 0.086, HONEY if i % 3 else FIRE, 1.55))
			out.append(VoxelShape.cube(p + (frame.x * cos(phi) + frame.y * sin(phi)) * 0.084, 0.053, SILK, 0.98))
		_flare(out, b, UP, 0.65, t, 0, 10)
	if not c.wave.is_empty():
		var u := minf(1.0, t / float(c.cfg.flash_s))
		for i in 18:
			var v := flat.rotated(UP, float(c.wave.arc) * (i / 9.0 - 1.0))
			var p: Vector3 = c.wave.a + v * float(c.wave.r) * u
			_flare(out, p - UP * 0.43, UP, 0.94 + u * 0.53, t, i, 9)
			out.append(VoxelShape.cube(p + UP * (0.58 + u * 0.37), 0.116, SILK, 1.48))
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.069
		for i in 6:
			var d := flat.rotated(UP, TAU * i / 6.0)
			for j in 13:
				var u := j / 13.0
				var v := d.rotated(UP, sin(PI * u) * 0.4)
				var at := a + v * u * float(c.trap.r) + UP * u * u * 0.19
				out.append(VoxelShape.cube(at, 0.091 - u * 0.053, FIRE.lerp(SILK, u), 0.99))
			_flare(out, a + d * 0.46, UP, 0.34, t, i, 6)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var at: Vector3 = c.source.torso.global_position
		_crown(out, at + UP * 0.18, 0.35, t, 32)
		for i in 8:
			var d := flat.rotated(UP, TAU * i / 8.0 + t * 1.77)
			_flare(out, at + d * 0.24, (d - UP).normalized(), 0.79 if c.source.in_air() else 0.45, t, i, 9)


static func glows(c: Node) -> Array:
	var out := []
	for s: Dictionary in c.lifts:
		out.append({"at": s.at, "c": FIRE if s.heat > 0.0 else SILK, "e": 1.63, "r": 1.62})
	if not c.posts.is_empty():
		out.append({"at": c.posts[c.posts.size() >> 1] + UP, "c": FIRE, "e": 2.37, "r": 3.15})
	return out
