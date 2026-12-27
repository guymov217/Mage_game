extends RefCounted
## Curled copper stitches on open cuts, blackened briers with split
## gold tips and live green leaves. The torch is a moving double thread.
const UP := Vector3.UP
const HOT := Color("ff671b")
const GOLD := Color("ffdc56")
const LEAF := Color("8bea40")
const STEM := Color("3f9151")
const COAL := Color("2d1927")
const FLARE := [Color("fff3a8"), GOLD, HOT, Color("bc3125")]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[LEAF, GOLD, HOT], "cold":[Color("793126"), COAL],
		"size":0.055, "fill":0.12, "climb_s":0.13, "burn_s":0.24, "linger_s":0.39, "emit":0.77, "top":0.73}


static func knot() -> Dictionary:
	return {"colors":[STEM, LEAF, GOLD], "width_m":0.055, "turns":1.8, "bulk":1.25, "emit":0.42, "wrap_s":0.08}


static func line(out: Array, a: Vector3, b: Vector3, w: float, col: Color, light := 0.0) -> void:
	var steps := clampi(ceili(a.distance_to(b) / w), 1, 23)
	for i in steps:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / steps), w, col, light))


static func flame(out: Array, a: Vector3, w: float, t: float) -> void:
	for i in 5:
		var u := i * 0.25
		var b := a + Vector3(sin(t + 3.2 * u) * u, u * (2.95 + 0.65 * sin(1.41 * t)), 0.4 * u * cos(t)) * w
		out.append(VoxelShape.cube(b, w * (1.28 - u * 0.84), FLARE[mini(i, 3)], 1.26 - 0.77 * u))


static func ball(t: float, _speed: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO, 0.23, HOT, 1.1)]
	for sign_: float in [-1.0, 1.0]:
		for i in 16:
			var u := i / 15.0
			var v := Vector3.RIGHT.rotated(Vector3.BACK, t * 5.0 + 5.6 * u)
			var p := v * sign_ * (0.06 + sin(PI * u) * 0.135) + Vector3.BACK * (u * 0.92 - 0.15)
			out.append(VoxelShape.cube(p, 0.092 - 0.041 * u, (LEAF if i < 8 else STEM) if sign_ < 0 else (GOLD if i < 6 else HOT), 0.69))
			if i % 5 == 1:
				out.append(VoxelShape.cube(p + sign_ * v * 0.08, 0.064, GOLD, 1.12))
	return out


static func _brier(out: Array, p: Vector3, r: float, t: float, tall: bool, ready: bool) -> void:
	var h := (1.58 if tall else 0.93) * r
	var axis := Vector3.RIGHT.rotated(UP, t * 0.07)
	var fork := p + UP * h * 0.55
	line(out, p, fork, 0.115, COAL)
	for j in (5 if tall else 3):
		var d := axis.rotated(UP, float(j) * 2.4)
		var joint := fork + d * h * (0.37 - 0.05 * j) + UP * h * (j * 0.062 - 0.125)
		var tip := joint + (UP * 0.29 - d * 0.098) * h + d * 0.037 * sin(t + j)
		line(out, fork, joint, 0.091, COAL)
		line(out, joint, tip, 0.08, STEM)
		line(out, joint, joint + (d + UP * 0.39) * 0.2, 0.079, LEAF, 0.27)
		if ready:
			flame(out, tip, 0.105, t + j)
		else:
			out.append(VoxelShape.cube(tip, 0.095, GOLD, 0.56))
	if tall:
		for j in 5:
			var d := axis.rotated(UP, TAU * j / 5.0)
			for i in 17:
				var u := float(i) / 16
				var tip := p + d * u * 2.28 + d.cross(UP) * 0.19 * sin(6.26 * u) + UP * 0.052
				out.append(VoxelShape.cube(tip, 0.116 - 0.048 * u, HOT if i % 4 == 0 else COAL, 0.56 if i % 4 == 0 else 0.04))


static func draw(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.8 if calm else 6.3)
	for q: Dictionary in c.hedge:
		var progress := clampf(float(c.age) / float(c.cfg.arm_s), 0.14, 1.0)
		_brier(out, q.at, progress, t + (q.at as Vector3).z, q.tall, progress >= 1.0)
	for q: Dictionary in c.curls:
		var life := clampf((float(c.age) - float(q.born)) / 0.46, 0.0, 1.0)
		var side := (q.a as Vector3).direction_to(q.b).cross(UP)
		for i in 22:
			var u := i / 21.0 * minf(life * 3.5, 1.0)
			var tip := (q.a as Vector3).lerp(q.b, u) + UP * (0.1 + sin(u * PI) * 0.52) + side * 0.13 * sin(u * TAU * 1.5)
			var col := GOLD if i >= 19 else (HOT if life > 0.41 else LEAF)
			out.append(VoxelShape.cube(tip, 0.133 * (1.0 - 0.68 * life), col, 0.68))
	for q: Dictionary in c.stitches:
		if not is_instance_valid(q.part):
			continue
		var p: VoxelPart = q.part
		var v: Vector3 = q.lp
		var at := p.to_global(v + v.normalized() * 0.022)
		var axis := p.global_basis.x
		var tangent := p.global_basis.y
		line(out, at - axis * 0.12, at + axis * 0.12, 0.05, COAL)
		for i in 3:
			var a := at + axis * (i - 1) * 0.068
			line(out, a - tangent * 0.056, a + tangent * 0.056 + axis * 0.03, 0.03, GOLD if c.age - q.born < 0.21 else COAL, 0.54)
	if not c.jet.is_empty():
		var start: Vector3 = c.jet.from
		var end: Vector3 = c.jet.to
		var dir: Vector3 = c.jet.dir
		var tangent := dir.cross(UP).normalized()
		var n := clampi(ceili(start.distance_to(end) / 0.082), 1, 174)
		for i in n:
			var u := float(i) / n
			var a := start.lerp(end, u)
			var offset := tangent.rotated(dir, t * 1.3 + u * 17.5) * 0.064
			out.append(VoxelShape.cube(a + offset, 0.079, GOLD, 0.92))
			out.append(VoxelShape.cube(a - offset, 0.068, LEAF if i % 6 < 4 else HOT, 0.64))
		flame(out, end, 0.106, t)
	if not c.trap.is_empty():
		for j in 3:
			var d := Vector3.RIGHT.rotated(UP, TAU * j / 3.0)
			var a: Vector3 = c.trap.at + UP * 0.04
			var b := a + d * 0.8
			line(out, a, b, 0.071, STEM)
			line(out, b, b + d.cross(UP) * 0.23 - d * 0.28, 0.07, HOT, 0.65)
			if c.age >= c.trap.arm:
				flame(out, b, 0.064, t + j)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var body: VoxelPart = c.source.torso
		for j in 15:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 15.0)
			var a := body.to_global(d * 0.306 + UP * (-0.18 + sin(t + j * 0.86) * 0.036))
			line(out, a, a + UP * 0.087 + d.cross(UP) * 0.063, 0.04, GOLD if j % 2 == 0 else LEAF, 0.46)
	for knot: Variant in c.grips:
		if is_instance_valid(knot) and not knot.done:
			for j in 8:
				var a: Vector3 = knot.anchor + Vector3.RIGHT.rotated(UP, TAU * j / 8.0) * 0.35 + UP * 0.083
				flame(out, a, 0.079, t + j)
