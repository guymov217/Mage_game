extends RefCounted
## Blue-steel bicycle teeth with a brass axle. The centre pin and the
## three swept spokes keep the rotation readable even on a short pass.
const BLACK := Color("283a51")
const STEEL := Color("9fb3c8")
const TIP := Color("edffff")
const ICE := Color("58c7ff")
const GOLD := Color("ffc15b")
const UP := Vector3.UP


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [STEEL, GOLD], "cold": [BLACK, STEEL],
		"fill": 0.06, "size": 0.039, "emit": 1.13, "climb_s": 0.11, "burn_s": 0.18,
		"linger_s": 0.31, "top": 0.62}


static func _wheel(out: Array, a: Vector3, normal: Vector3, r: float, t: float, n := 12, blunt := false) -> void:
	var b := SolidPieces.basis_fwd(normal)
	var step := TAU / n
	var wid := r * step * 0.55
	var roll := t * 9.79
	out.append(VoxelShape.cube(a, r * 0.62, BLACK, 0.21))
	for k: float in [-1.0, 1.0]:
		out.append(VoxelShape.cube(a + normal * r * k * 0.28, r * 0.39, GOLD, 0.81))
	for i in n:
		var d := b.x.rotated(normal, roll + step * i)
		var side := normal.cross(d)
		var rim := a + d * r * 0.81
		out.append(VoxelShape.cube(rim, wid * 1.24, STEEL, 0.36, 1.0, 0.91))
		out.append(VoxelShape.cube(rim - side * wid * 0.84, wid * 1.08, BLACK, 0.21))
		if i % 3 == 0:
			out.append(VoxelShape.cube(a + d * r * 0.53 - side * r * 0.11, r * 0.34, STEEL, 0.27))
			out.append(VoxelShape.cube(a + d * r * 0.32 - side * r * 0.18, r * 0.24, BLACK, 0.21))
		if not blunt:
			var bright := i % 4 == 0
			var at := rim + d * r * 0.224 + side * wid * 0.29
			out.append(VoxelShape.cube(at, wid * 0.89, TIP if bright else ICE, 1.88 if bright else 0.94))
			out.append(VoxelShape.cube(at + side * wid * 0.64, wid * 0.52, TIP, 1.01))


static func flight(t: float, _speed: float, r: float) -> Array:
	var out := []
	var normal := UP.rotated(Vector3.RIGHT, 0.72).rotated(Vector3.FORWARD, 0.36 * sin(t * 7.23))
	_wheel(out, Vector3.ZERO, normal, r, t)
	for i in 24:
		var u := fposmod(i / 24.0 + t * 3.07, 1.0)
		var d := -1.0 if i % 2 else 1.0
		var a := Vector3.BACK * (r + u * 0.66) + Vector3.RIGHT * r * d * (1.0 - u * 0.6)
		a += UP * r * sin(t * 12.6 - u * TAU) * 0.41 * d
		out.append(VoxelShape.cube(a, (0.32 - u * 0.27) * r, GOLD if i % 6 == 1 else ICE, 1.53 - u))
	return out


static func _bar(out: Array, a: Vector3, b: Vector3, w: float, tint: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / w))
	for i in n + 1:
		out.append(VoxelShape.cube(a.lerp(b, i / float(n)), w * 1.06, tint, 0.31, 1.0, 0.8))


static func _clockwork(out: Array, crab: Dictionary, t: float) -> void:
	var h := float(crab.stride) * 11.1
	var a: Vector3 = crab.foot + UP * (0.302 + sin(h) * 0.026)
	var f: Vector3 = crab.dir
	var side := f.cross(UP)
	_wheel(out, a, UP, 0.363, t, 12, crab.blunt)
	for k: float in [1.0, -1.0]:
		for i in 3:
			var d := (side * k + f * (i - 1) * 0.97).normalized()
			var phase := h + i * PI + k * PI * 0.5
			var pivot := a + d * 0.387 + UP * 0.112
			var sole: Vector3 = crab.foot + d * 0.59 + UP * (0.051 + maxf(sin(phase), 0.0) * 0.11) + f * cos(phase) * 0.13
			_bar(out, a + d * 0.14, pivot, 0.076, BLACK)
			_bar(out, pivot, sole, 0.063, STEEL)
			out.append(VoxelShape.cube(pivot, 0.114, GOLD, 0.92))
			out.append(VoxelShape.cube(sole, 0.095, BLACK, 0.16))
		var eye := a + side * k * 0.124 + UP * 0.141 + f * 0.22
		out.append(VoxelShape.cube(eye, 0.129, BLACK, 0.21))
		out.append(VoxelShape.cube(eye + f * 0.08, 0.075, GOLD, 1.74))
		var claw := a + side * k * (0.24 + sin(t * 8.41) * 0.08) + f * 0.441
		_wheel(out, claw, side.rotated(UP, k * 0.35), 0.162, -k * t, 9, crab.blunt)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP)
	for d: Dictionary in c.discs:
		if not is_instance_valid(d.tile.p):
			continue
		var axis: Vector3 = d.tile.p.global_basis * d.e
		var slip := float(c.cfg.mill_m) * Tuning.f("combo.payload_share") * float(d.f.S)
		var u := minf((t - float(d.born)) / Tuning.f("combo.disc_saw.spin_s"), 1.0)
		var cut: Vector3 = d.at + d.face * 0.028
		var at := cut + axis * slip * (u * 2.0 - 1.0)
		_bar(out, cut - axis * slip, at, 0.041, BLACK)
		_wheel(out, at + d.face * 0.117, axis.cross(d.face).normalized(), float(c.cfg.disc_m), 0.0 if d.done else t, 12, d.done)
		if not d.done:
			for j in 18:
				var v := fposmod(j / 18.0 + t * 3.7, 1.0)
				var p: Vector3 = at + (d.face * 0.56 - axis * 0.24 + UP * (0.14 + sin(j * 2.4) * 0.39)) * v - UP * v * v * 0.54
				out.append(VoxelShape.cube(p, 0.042 - v * 0.024, GOLD if j % 3 else TIP, 2.1 - v))
	for e: Dictionary in c.shards:
		if not is_instance_valid(e.body):
			continue
		for i in 4:
			for j in 3:
				var p: Vector3 = e.body.to_global(Vector3((i - 1.5) * 0.044, (j - 1) * 0.047, 0.0))
				out.append(VoxelShape.cube(p, 0.049, GOLD if j == 0 else STEEL, 1.12 if j == 0 else 0.26))
	for b: Dictionary in c.rack:
		var base: Vector3 = b.foot + forward * 0.178
		_bar(out, base - side * 0.351 + UP * 0.09, base + side * 0.351 + UP * 0.09, 0.164, BLACK)
		_bar(out, base, base + UP * 1.46, 0.126, STEEL)
		for j in 2:
			var p: Vector3 = b.foot + UP * (0.49 + 0.903 * j)
			_wheel(out, p, forward, 0.397, t if j else -t, 12, b.blunt)
	if not c.crab.is_empty():
		_clockwork(out, c.crab, t)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at
		for i in range(-2, 3):
			var p := a + side * i * 0.284
			_bar(out, p - forward * 0.55, p + forward * 0.55, 0.132, BLACK)
			if i % 2 == 0:
				_wheel(out, p + UP * (0.061 + 0.057 * sin(t * 4.74 + i)), side.rotated(UP, 0.47), 0.318, t * 0.43, 12, c.trap.blunt)
		for k: float in [-1.0, 1.0]:
			_bar(out, a + forward * k * 0.57 - side * 0.71, a + forward * k * 0.57 + side * 0.71, 0.147, STEEL)
	if not c.rail.is_empty():
		var a: Vector3 = c.rail.from
		var b: Vector3 = c.rail.to
		var n := clampi(ceili(a.distance_to(b) / 0.159), 1, 108)
		for i in n:
			var u := fposmod(i + t * 21.4, n) / n
			var d := side.rotated(c.rail.dir, u * 13.2 - t * 2.93)
			for k: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(a.lerp(b, u) + d * k * 0.144, 0.049, STEEL if i % 6 else ICE, 0.87))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var arm: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(arm) and not arm.severed:
				var d := arm.global_basis.x * (-1.0 if key == "forearmL" else 1.0)
				_wheel(out, arm.global_position + d * 0.142, d, 0.195, t, 9)


static func glows(c: Node) -> Array:
	var out := []
	for d: Dictionary in c.discs:
		if out.size() < 3 and not d.done:
			out.append({"at": d.at, "e": 1.51, "r": 1.94, "c": GOLD})
	if not c.crab.is_empty():
		out.append({"at": c.crab.foot + UP * 0.47, "e": 1.34, "r": 2.14, "c": ICE})
	if out.is_empty() and not c.rack.is_empty():
		out.append({"at": c.rack[c.rack.size() >> 1].at, "e": 1.67, "r": 3.36, "c": ICE})
	return out.slice(0, 3)
