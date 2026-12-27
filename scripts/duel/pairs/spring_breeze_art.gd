extends RefCounted
## Paired winged seeds drift on long warm ribbons. Each repaired root
## opens a small white blossom, independent of the travelling gust.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const GOLD := Color("fcb947")
const SILK := Color("fff3ca")
const PINK := Color("ff9e95")
const TIP := Color("c4fa6a")
const GREEN := Color("549946")
const BUDS := [GOLD, SILK, PINK, TIP]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[TIP, GOLD, PINK], "cold":[SILK, GREEN], "size":0.061, "fill":0.13,
		"climb_s":0.1, "burn_s":0.22, "linger_s":0.42, "emit":0.44, "top":0.87}


static func _wing(out: Array, at: Vector3, fwd: Vector3, side: Vector3, k: float, rose: bool) -> void:
	out.append(VoxelShape.cube(at, 0.063 * k, GOLD, 0.66))
	for sign_: float in [-1.0, 1.0]:
		var offset := (side * sign_ * 0.09 - fwd * 0.084) * k
		out.append(VoxelShape.cube(at + offset * 0.73, 0.072 * k, SILK, 0.47))
		out.append(VoxelShape.cube(at + offset * 1.51, 0.081 * k, PINK if rose else TIP, 0.31))


static func _bloom(out: Array, at: Vector3, k: float) -> void:
	var a := at + UP * 0.32 * k
	Draw.line(out, at, a, 0.047, GREEN)
	for i in 5:
		var v := Vector3.RIGHT.rotated(UP, i * TAU / 5.0)
		out.append(VoxelShape.cube(a + v * 0.098 * k, 0.097 * k, PINK if i == 1 else SILK, 0.44))
		out.append(VoxelShape.cube(at + v * 0.083 * k + UP * 0.099 * k, 0.084 * k, TIP, 0.13))
	out.append(VoxelShape.cube(a + UP * 0.04, 0.09 * k, GOLD, 0.83))


static func _flight(out: Array, wind: RefCounted, g: Dictionary, t: float) -> void:
	var head: float = wind.head(g)
	var tail: float = wind.tail(g)
	var n := 21 if g.ring else (10 if float(g.half) > 0.25 else 4)
	for i in n:
		var turn := TAU * i / n if g.ring else lerpf(-float(g.half), float(g.half), float(i) / (n - 1))
		var dir := (g.dir as Vector3).rotated(UP, turn)
		var side := dir.cross(UP).normalized()
		var phase := t + i * 2.38
		var travel := lerpf(tail, head, 0.83 + 0.15 * sin(phase))
		var lift := UP * (0.36 * cos(phase) + 0.12 * sin(2.0 * phase))
		var a: Vector3 = g.from + dir * travel + lift
		var l := minf(travel, 0.93 + 0.27 * sin(phase))
		for j in 8:
			var u := float(j) / 8.0
			var p := a - dir * u * l + side * (0.12 * sin(u * PI) * sin(phase))
			out.append(VoxelShape.cube(p, 0.1 - u * 0.051, SILK if j % 4 else TIP, 0.56 - u * 0.22))
		_wing(out, a, dir, side.rotated(dir, phase), 1.11, i % 3 == 0)


static func draw(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.6 if calm else 4.1)
	var dir: Vector3 = c.flat_aim()
	for g: Dictionary in c.wind.gusts:
		_flight(out, c.wind, g, t)
	for q: Dictionary in c.buds:
		var u := (float(c.age) - float(q.start)) / 0.76
		var strength := maxf(0.09, sin(u * PI))
		if q.cut:
			_wing(out, q.at + UP * u * 0.72, UP, dir.rotated(UP, t), 1.19 * strength, true)
		else:
			_bloom(out, q.at, strength)
	for base: Vector3 in c.hedges:
		var high: bool = c.spec.form == "raise"
		var n := 8 if high else 2
		for j in n:
			var stem := Vector3.RIGHT.rotated(UP, j * TAU / n)
			var a := base + stem * (1.63 if high else 0.21)
			_bloom(out, a, 1.0)
			var v := fposmod(0.51 * t + j * 0.39 + a.z * 0.39, 1.0)
			var k := clampf(float(c.age) / float(c.cfg.arm_s), 0.14, 1.0)
			var p := a + UP * (0.35 + v * k * (2.06 if high else 1.36))
			p += stem.cross(UP) * sin(t + j + v) * 0.18
			Draw.line(out, p - UP * 0.37 * k, p, 0.066, SILK, 0.63)
			_wing(out, p, UP, stem, 1.15, j % 2 == 0)
	if not c.trap.is_empty():
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
			var at: Vector3 = c.trap.at + UP * 0.055
			var end := at + d * 0.81 + UP * 0.037 * sin(t + i)
			Draw.line(out, at, end, 0.069, GREEN)
			_wing(out, end, d, d.cross(UP), 1.17, i % 2 == 0)
		if c.age >= c.trap.arm:
			_bloom(out, c.trap.at, 1.26)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 8:
			var d := Vector3.RIGHT.rotated(UP, i * TAU / 8.0 + t * 0.43)
			var p: Vector3 = c.source.torso.global_position + d * 0.36 + UP * 0.16 * sin(i * 2.2 + t)
			_wing(out, p, d.cross(UP), UP, 0.8, i % 2 == 1)
