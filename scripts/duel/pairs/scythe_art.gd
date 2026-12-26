extends RefCounted
## A thin gilded cutting lip, backed by mint vanes. All renderers keep the
## tips at the height of the physical edge, even during the wind-up.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const GOLD := Blade.GOLD
const MINT := Color("9cffe1")
const SEA := Color("2bbda9")
const BRASS := Color("af7330")
const UP := Vector3.UP


static func tip(_t: float, _speed: float) -> Array:
	return [VoxelShape.cube(Vector3.ZERO, 0.076, GOLD, 0.94)]


static func crescent(out: Array, at: Vector3, dir: Vector3, half: float, t: float, wind := true) -> void:
	var d := dir.slide(UP).normalized()
	if d.is_zero_approx():
		d = Vector3.FORWARD
	var side := d.cross(UP)
	var n := clampi(ceili(half / 0.066), 5, 40)
	var step := half / n
	for i in range(-n, n + 1):
		var u := float(i) / n
		var p := at + half * (side * u - d * u * u * 0.31)
		var broad := 1.0 - u * u
		out.append(VoxelShape.cube(p, step * 1.24, GOLD, 0.85, 1.0, 0.84))
		if broad > 0.12:
			out.append(VoxelShape.cube(p - d * step * 1.04, step * 1.14, BRASS, 0.15, 1.0, 0.95))
		if not wind or broad < 0.05:
			continue
		var wave := smoothstep(-0.45, 1.0, cos(u * 8.0 - 5.0 * t))
		out.append(VoxelShape.cube(p - d * step * 2.18, step * (1.04 + 0.34 * wave), MINT, 0.63))
		if i % 3 == 0:
			# Thin streamers on the back make the leading side immediately visible.
			for j in 5:
				var v := (j + fposmod(t * 11.0, 1.0)) / 5.0
				var trail := d * (0.14 + v * 0.5) - side * sin(v * 3.8) * u * 0.13
				out.append(VoxelShape.cube(p - trail * half, step * (1.0 - v), SEA.lerp(MINT, wave), 0.46))


static func _breeze(out: Array, a: Vector3, b: Vector3, t: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.082), 1, 160)
	for i in n:
		var u := (i + fposmod(t * 19.0, 1.0)) / n
		out.append(VoxelShape.cube(a.lerp(b, u), 0.047, MINT if i % 5 < 2 else SEA, 0.43))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for f: Dictionary in c.flights:
		crescent(out, f.at, f.d, float(f.half), t, not f.has("blunted"))
	for stuck: Dictionary in c.stuck:
		if is_instance_valid(stuck.b):
			crescent(out, stuck.b.to_global(stuck.a), stuck.b.global_basis * stuck.d, 0.39, t, false)
	for s: Dictionary in c.streaks:
		if not is_instance_valid(s.p):
			continue
		var u := clampf((t - float(s.born)) / float(c.cfg.trail_s), 0.0, 1.0)
		var mid: Vector3 = s.p.to_global(s.local)
		for i in range(-6, 7):
			var at := mid + (s.dir as Vector3).cross(UP) * i * (0.043 + u * 0.02)
			out.append(VoxelShape.cube(at, 0.038 * (1.0 - u), GOLD, 0.83))
			var drift := (s.dir as Vector3).slide(UP) * (0.13 + u * 0.32)
			var flutter := UP * u * sin(i * 1.3 + 7.0 * u) * 0.11
			out.append(VoxelShape.cube(at + drift + flutter, 0.063 * (1.0 - u), MINT, 0.53))
	if c.plane != null:
		var a: Vector3 = c.plane.base
		var far: Vector3 = a + c.plane.d * c.plane.length
		var span: float = c.plane.half
		match c.spec.form:
			"beam":
				for sign_: float in [-1.0, 1.0]:
					var wing: Vector3 = c.plane.across * span * sign_
					_breeze(out, a.lerp(far, 0.09) + wing, far + wing, t)
				for i in 5:
					var u := 0.09 + 0.91 * fposmod(t * 1.4 + i / 5.0, 1.0)
					crescent(out, a.lerp(far, u), c.plane.d, span, t + i)
			"wall":
				for sign_: float in [-1.0, 1.0]:
					crescent(out, c.pivot + d * sign_ * 0.17, d * sign_, span, t)
					var foot: Vector3 = c.pivot + side * span * sign_
					for j in 12:
						var u := j / 11.0
						var curl := side * sign_ * sin(u * PI) * 0.14
						out.append(VoxelShape.cube(foot - UP * u * float(c.cfg.waist_m) + curl, 0.084, BRASS if j % 3 else GOLD, 0.32))
			"raise":
				var path: Vector3 = c.plane.across
				var w: float = c.plane.length * 0.5
				crescent(out, a.lerp(far, 0.5) + path * 0.12, path, w, t)
				_breeze(out, a - UP * float(c.cfg.waist_m), a, t)
				for i in 3:
					_breeze(out, a + path * i * 0.055, far + path * i * 0.055, t + i * 0.07)
	if c.fan.is_finite():
		for i in 8:
			var way := d.rotated(UP, TAU * i / 8.0 + t * 2.5)
			crescent(out, c.fan + way * c.radius, way, maxf(0.12, c.radius * 0.41), t)
	if not c.trap.is_empty():
		var r: float = c.trap.r
		var ready := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
		for sign_: float in [-1.0, 1.0]:
			var way := d * sign_
			var base: Vector3 = c.trap.at + UP * (0.056 + 0.02 * ready)
			crescent(out, base + way * r * 0.68, -way, r * 0.77, t, false)
			_breeze(out, base + way * r * 0.85 + side * r * 0.49, base - way * r * 0.39 - side * r * 0.14, t)
			for i in 5:
				var mark := base + side * sign_ * (i * 0.084 + 0.22)
				out.append(VoxelShape.cube(mark, 0.066, MINT, 0.22 + ready * 0.7))
	if c.coat > 0.0 and c.halo.is_finite():
		for i in 3:
			var way := d.rotated(UP, t * 4.9 + TAU * i / 3.0)
			crescent(out, c.halo + way * 0.8, way, 0.86, t)
