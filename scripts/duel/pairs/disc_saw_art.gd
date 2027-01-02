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


## The disc itself: one body of steel, turned as a whole, so its teeth run and never swim. Null where nothing is drawn.
static func disc(holder: Node3D, r: float) -> VoxelShape:
	if DisplayServer.get_name() == "headless":
		return null
	var v := VoxelShape.new()
	holder.add_child(v)
	var s := r / 7.0
	var cells := []
	for ix in range(-7, 8):
		for iy in range(-7, 8):
			var q := Vector2(ix, iy) * s
			var d := q.length() / r
			if d > 0.93 or d < 0.1:
				continue
			var turn := q.angle()
			if d > 0.38 and d < 0.62 and fposmod(turn + 0.5, TAU / 5.0) < 0.62:
				continue                                                      # (five windows: its turning can be seen)
			var tint := STEEL.lerp(BLACK, 0.55) if d < 0.34 else (TIP.lerp(STEEL, 0.45) if d > 0.78 else STEEL.lerp(BLACK, 0.18 if int(d * 9.0) % 2 else 0.0))
			cells.append(VoxelShape.cube(Vector3(q.x, q.y, 0.0), s * 1.02, tint, 0.1, 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		for i in 6:
			var q := Vector2.from_angle(i * TAU / 6.0) * r * 0.16
			cells.append(VoxelShape.cube(Vector3(q.x, q.y, side * s * 0.9), s * 1.1, GOLD, 0.35, 1.0, 0.9))
	var n := 22
	for i in n:
		var u := Vector2.from_angle(i * TAU / n)
		var t := u.orthogonal()
		for k: Array in [[0.98, 0.0, 1.25], [1.08, 0.05, 1.0], [1.17, 0.1, 0.72]]:
			var q := u * r * float(k[0]) + t * r * float(k[1])
			cells.append(VoxelShape.cube(Vector3(q.x, q.y, (0.12 if i % 2 else -0.12) * s), s * float(k[2]), TIP, 0.5, 1.0, 1.0))
	v.set_cubes(cells)
	return v


static func set_disc(v: Variant, at: Vector3, way: Vector3, _r: float, spin: float, lean: float, blunt := false) -> void:
	if not is_instance_valid(v):
		return
	var side := way.cross(UP).normalized()
	var up := UP.rotated(way, lean)
	side = side.rotated(way, lean)
	(v as VoxelShape).global_transform = Transform3D(Basis(way, up, side), at) * Transform3D(Basis(Vector3.BACK, -spin), Vector3.ZERO)
	if blunt:
		v.set_fade(1.0, 0.2)


static func _groove(c: Node, out: Array) -> void:
	for g: Array in c.grooves:
		var old := float(c.age) - float(g[2])
		var at: Vector3 = g[0]
		out.append(VoxelShape.cube(at - UP * 0.022, 0.07, BLACK.darkened(0.6), 0.0))
		if old < 0.7:
			var hot := 1.0 - old / 0.7
			out.append(VoxelShape.cube(at - UP * 0.012, 0.05, Color("ff7a22").lerp(Color("5a1a08"), 1.0 - hot), 2.6 * hot))


static func _bar(out: Array, a: Vector3, b: Vector3, w: float, tint: Color) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / w))
	for i in n + 1:
		out.append(VoxelShape.cube(a.lerp(b, i / float(n)), w * 1.06, tint, 0.31, 1.0, 0.8))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP)
	_groove(c, out)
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
		if not b.has("node"):
			b["node"] = disc(c, float(c.cfg.disc_m))
		var up := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
		set_disc(b.node, (b.at as Vector3) - UP * (1.0 - up) * float(c.cfg.disc_m) * 2.0, forward, 0.0, float(b.spin) + t * 21.0, 0.0, b.blunt)
		_bar(out, (b.foot as Vector3) - forward * 0.3 - UP * 0.02, (b.foot as Vector3) + forward * 0.3 - UP * 0.02, 0.06, BLACK.darkened(0.5))
	if not c.arm.is_empty():
		if not c.arm.has("node"):
			c.arm["node"] = disc(c, float(c.cfg.disc_m))
		set_disc(c.arm.node, c.arm.at, c.arm.way, 0.0, c.arm.spin, 0.0)
	if not c.crab.is_empty():
		var fin: Dictionary = c.crab
		if not fin.has("node"):
			fin["node"] = disc(c, float(c.cfg.fin_m))
		var out_k := minf(minf(t / 0.35, 1.0), maxf(0.0, (float(c.cfg.crab_s) - t) / 0.4))
		set_disc(fin.node, (fin.foot as Vector3) - UP * (1.0 - out_k) * float(c.cfg.fin_m), fin.dir, 0.0, fin.spin, sin(t * 3.0) * 0.05, fin.blunt)
		for i in 10:
			var a: Vector3 = fin.foot + (fin.dir as Vector3) * (i / 9.0 - 0.5) * float(c.cfg.fin_m) * 2.1
			for k: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(a + (fin.dir as Vector3).cross(UP) * k * 0.11 + UP * 0.02 * float(i % 3), 0.09, Color("8d8a86").darkened(0.1 * (i % 2)), 0.0))
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at
		for i in range(-2, 3):
			var p := a + side * i * 0.284
			_bar(out, p - forward * 0.55, p + forward * 0.55, 0.132, BLACK)
			if i % 2 == 0:
				_wheel(out, p + UP * (0.061 + 0.057 * sin(t * 4.74 + i)), side.rotated(UP, 0.47), 0.318, t * 0.43, 12, c.trap.blunt)
		for k: float in [-1.0, 1.0]:
			_bar(out, a + forward * k * 0.57 - side * 0.71, a + forward * k * 0.57 + side * 0.71, 0.147, STEEL)
	if not c.arm.is_empty() and not c.rail.is_empty():
		var a: Vector3 = c.rail.from
		var b: Vector3 = c.arm.at
		var n := clampi(ceili(a.distance_to(b) / 0.11), 1, 120)
		for i in n:                                                     # a jointed iron arm, thin, with a bright rod in it
			var at := a.lerp(b, float(i) / n)
			out.append(VoxelShape.cube(at, 0.085 if i % 8 else 0.15, BLACK if i % 8 else GOLD, 0.2, 1.0, 0.8))
			if i % 2 == 0:
				out.append(VoxelShape.cube(at + UP * 0.06, 0.04, STEEL, 0.6, 1.0, 1.0))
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
	for d: Dictionary in c.rolls:
		if out.size() < 3 and float(d.lie) < 0.0:
			out.append({"at": d.p.pos - UP * 0.15, "e": 1.9, "r": 2.2, "c": GOLD})
	if not c.crab.is_empty():
		out.append({"at": c.crab.foot + UP * 0.3, "e": 1.8, "r": 2.4, "c": GOLD})
	if out.is_empty() and not c.rack.is_empty():
		out.append({"at": c.rack[c.rack.size() >> 1].at, "e": 1.67, "r": 3.36, "c": ICE})
	return out.slice(0, 3)
