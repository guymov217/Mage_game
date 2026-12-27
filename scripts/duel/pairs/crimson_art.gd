extends RefCounted
## A hollow dark red sail with a single hot white rim. Pools grow veins from
## their centre, hanging blades draw a descending arc of mercury-like drops.
const Ink := preload("res://scripts/duel/pairs/blood_arc_art.gd")
const WINE := [Color("420d29"), Color("820e37"), Color("d81f49"), Color("fd546b")]
const PEARL := [Color("ff827d"), Color("ffe0be"), Color("fff3e1")]
const UP := Vector3.UP


static func blade(out: Array, at: Vector3, way: Vector3, turn: float, span: float, t: float) -> void:
	var e := Ink.Side.edge(way, turn)
	var dw := span * 0.145
	for j in range(-8, 9):
		var u := j / 8.0
		var arch := 1.0 - u * u
		var q := at + e * u * span + way * (arch - 0.64) * span * 0.74
		Ink.point(out, q, dw * 1.15, PEARL[2] if absf(u) < 0.6 else PEARL[0], 0.78)
		Ink.point(out, q - way * dw, dw * (0.82 + arch * 0.84), WINE[2], 0.29)
		if j % 2 == 0:
			Ink.point(out, q - way * dw * (1.06 + arch), dw * 1.74 * arch, WINE[1], 0.11)
		Ink.point(out, q - way * dw * (1.5 + 2.12 * arch), dw * 1.04, WINE[0], 0.11)
		if j % 3 == 0:
			var a := fposmod(t * 3.76 + j * 0.26, 1.0)
			Ink.point(out, q - way * dw * (1.0 + a * 5.1), dw * (1.0 - a), WINE[3], 0.56)


static func flying(t: float, speed: float, turn: float, half_m: float) -> Array:
	var out := []
	blade(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.91, t)
	var e := Ink.Side.edge(Vector3.FORWARD, turn)
	for j in 21:
		var u := fposmod(t * 3.19 + j / 21.0, 1.0)
		var tint: Color = PEARL[0] if j % 6 == 0 else WINE[2]
		var q := Vector3.BACK * (0.073 + minf(0.87, speed * 0.049) * u)
		q += e * half_m * sin(u * 6.29 + t * 6.6) * (1.0 - u) * 1.36
		Ink.point(out, q, (1.0 - u) * 0.088, tint, 0.34)
	return out


static func _pool(out: Array, at: Vector3, r: float, flat: Vector3, t: float, arm: float) -> void:
	var u := smoothstep(0.0, arm, t)
	var pulse := sin(t * 4.62) * 0.5 + 0.5
	for j in 9:
		var dir := flat.rotated(UP, j * TAU / 9.0)
		var side := dir.cross(UP)
		for k in 10:
			var f := (k + 1.0) / 10.0
			var q := at + dir * f * r * u + side * r * sin(f * PI + j) * f * 0.24 + UP * 0.029
			Ink.point(out, q, r * (0.235 - 0.17 * f), WINE[0] if k % 2 else WINE[1], 0.12)
			Ink.point(out, q + UP * r * 0.091, r * (0.096 - 0.04 * f), WINE[3] if absf(f - pulse) < 0.1 else WINE[2], 0.35)
			if k == 8 and j % 2:
				blade(out, q + UP * (0.131 + 0.042 * pulse), UP, j * 0.57, r * 0.22, t)
	Ink.point(out, at + UP * (0.144 + 0.093 * pulse), 0.141, PEARL[1], 0.61)


static func paint(out: Array, c: Node) -> void:
	Ink.field(out, c, blade, PEARL[1], false)
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	if not c.trap.is_empty():
		_pool(out, c.trap.at, c.trap.r, flat, t, c.cfg.arm_s)
	var h := float(c.cfg.wall_high_m) * smoothstep(0.0, 0.17, t)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var swing := sin(t * 2.44 + i * 1.27)
		var top := foot + UP * (h + 0.126 * swing) + side * 0.083 * swing
		Ink.point(out, top, 0.166, WINE[1], 0.14)
		Ink.point(out, top + UP * 0.076, 0.104, PEARL[0], 0.44)
		for j in 6:
			Ink.point(out, top - UP * j * 0.058, 0.07, WINE[3] if j % 2 else WINE[2], 0.34)
		var edge := side.rotated(flat, swing * 0.138)
		blade(out, top - UP * 0.82, edge, PI / 3.0, 0.619, t)
		for j in 6:
			var a := fposmod(t * 1.46 + 0.159 * j + 0.12 * i, 1.0)
			var q := top - UP * (1.394 + a * a * 0.58) - side * 0.276
			Ink.point(out, q, 0.094 * (1.0 - a * 0.6), PEARL[0] if j == 0 else WINE[2], 0.42)


static func glow(c: Node) -> Array:
	return Ink.lamps(c, WINE[3])
