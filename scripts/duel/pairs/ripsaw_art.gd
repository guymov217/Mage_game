extends RefCounted
## Teeth catch pale highlights on their leading faces. The rune waits with
## its jaws open, the curtain carries two reels of teeth in opposite directions.
const Ink := preload("res://scripts/duel/pairs/blood_arc_art.gd")
const GOLD := [Color("964520"), Color("efa63b"), Color("ffe680"), Color("fff2bd")]
const RUST := [Color("641323"), Color("bc1830"), Color("ff4530"), Color("ffa868")]
const UP := Vector3.UP


static func blade(out: Array, at: Vector3, way: Vector3, turn: float, span: float, t: float) -> void:
	var side := Ink.Side.edge(way, turn)
	var n := side.cross(way).normalized()
	var step := span * 0.146
	for i in range(-7, 8):
		var u := i / 7.0
		var q := at + side * span * u - way * span * u * u * 0.53
		var tint: Color = GOLD[3] if posmod(i - int(t * 37.0), 11) == 0 else GOLD[2]
		Ink.point(out, q, step * 1.4, tint, 0.47)
		Ink.point(out, q - way * step * 0.86, step * 1.08, GOLD[0], 0.09)
		if i % 2 == 0:
			Ink.point(out, q + way * step, step * 1.32, RUST[1], 0.27)
			Ink.point(out, q + way * step * 1.94 + side * step * 0.5, step * 0.91, RUST[2], 0.48)
	for s: float in [-1.0, 1.0]:
		Ink.point(out, at + n * s * step, step * 1.5, GOLD[1], 0.16)
		Ink.point(out, at + n * s * step * 1.84, step * 0.86, RUST[0], 0.1)


static func flying(t: float, speed: float, turn: float, half_m: float) -> Array:
	var out := []
	blade(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.68, t)
	var side := Ink.Side.edge(Vector3.FORWARD, turn)
	for j in 12:
		var u := fposmod(t * 5.67 + j / 12.0, 1.0)
		var q := Vector3.BACK * (0.08 + minf(0.79, speed * 0.038) * u)
		q += side * half_m * (1.0 if j % 2 else -1.0) * (1.41 - 0.7 * u)
		Ink.point(out, q, (1.0 - u) * 0.074, GOLD[2] if j % 3 else RUST[2], 0.68)
	return out


static func _jaws(out: Array, at: Vector3, r: float, side: Vector3, flat: Vector3, t: float, arm: float) -> void:
	var rise := smoothstep(0.0, arm, t)
	for s: float in [-1.0, 1.0]:
		for j in range(-9, 10):
			var u := j / 9.0
			var q := at + side * r * u * 0.84 + flat * s * r * (0.71 - u * u * 0.42)
			q += UP * (0.034 + 0.046 * rise)
			Ink.point(out, q, r * 0.136, GOLD[0], 0.12)
			Ink.point(out, q + UP * r * 0.059, r * 0.094, GOLD[2], 0.43)
			if j % 2:
				var bite := (UP * rise - flat * s * 0.71) * (1.0 - 0.18 * u * u)
				Ink.point(out, q + r * bite * 0.118, r * 0.14, RUST[1], 0.16)
				Ink.point(out, q + r * bite * 0.213, r * 0.087, RUST[2], 0.44)
		Ink.point(out, at + side * s * 0.81 * r + UP * 0.08, r * 0.21, GOLD[1], 0.21)
	blade(out, at + UP * 0.064, flat, -PI / 6.0, r * (0.35 + sin(t * 6.0) * 0.046), t)


static func paint(out: Array, c: Node) -> void:
	Ink.field(out, c, blade, GOLD[2], true)
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	if not c.trap.is_empty():
		_jaws(out, c.trap.at, c.trap.r, side, flat, t, c.cfg.arm_s)
	var h := float(c.cfg.wall_high_m) * smoothstep(0.0, 0.18, t)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var s := 1.0 if i % 2 == 0 else -1.0
		for j in 23:
			var u := (j + fposmod(s * t * 8.0, 1.0)) / 23.0
			var q := foot + UP * u * h + side * s * (0.076 - 0.19 * absf(2.0 * u - 1.0))
			Ink.point(out, q, 0.113, GOLD[1] if j % 3 else GOLD[2], 0.34)
			Ink.point(out, q - side * s * 0.084, 0.097, GOLD[0], 0.11)
			if j % 2 == 0:
				Ink.point(out, q + side * s * 0.092, 0.128, RUST[1], 0.24)
				Ink.point(out, q + (side * 0.186 + UP * 0.046) * s, 0.096, RUST[2], 0.47)
		blade(out, foot + UP * h, flat, -PI / 6.0, 0.217, t)


static func glow(c: Node) -> Array:
	return Ink.lamps(c, GOLD[2])
