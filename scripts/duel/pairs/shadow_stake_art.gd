extends RefCounted
## A split black obelisk and the victim's stretched cut-paper silhouette.
## The moving gilt stitch straightens with tension and splits on escape.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const INK := Color("170e2a")
const EDGE := Color("503070")
const GOLD := Color("ffd67c")
const LILAC := Color("dbbaff")


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[Hand.DEEP, INK, LILAC], "cold":[EDGE, GOLD], "size":0.056, "fill":0.09,
		"climb_s":0.15, "burn_s":0.23, "linger_s":0.37, "emit":0.58, "top":0.73}


static func fist(t: float, _speed: float) -> Array:
	var out := []
	Hand.far_cubes(out, Hand.facing(Vector3.ZERO, Vector3.FORWARD), 0.42, 0.78)
	for i in 9:
		var at := Vector3.DOWN * 0.094 + Vector3.FORWARD * (i * 0.063 - 0.11)
		out.append(VoxelShape.cube(at, 0.151 - i * 0.011, INK, 0.03))
		out.append(VoxelShape.cube(at + Vector3.RIGHT.rotated(Vector3.FORWARD, i * 0.32 + t * 6.0) * 0.083, 0.044, GOLD, 1.21))
	return out


static func _spike(out: Array, at: Vector3, axis: Vector3, h: float, power: float, t: float) -> void:
	var wing := axis.cross(UP)
	var n := clampi(ceili(10.0 * h), 5, 23)
	var step := h / n
	for i in n:
		var k := i / float(n)
		var p := at + UP * (step * (i + 0.5))
		var size := step * (1.94 - 0.89 * k)
		out.append(VoxelShape.cube(p, size, EDGE if i == n - 2 else INK, 0.09))
		var crest := sin(k * PI)
		for side: float in [-1.0, 1.0]:
			var w := p + wing * side * size * (0.57 + 0.88 * k * k) + UP * size * k
			out.append(VoxelShape.cube(w, size * 0.57, Hand.DEEP if i < n - 2 else GOLD, 0.32 + power * 0.76))
			var seam := p + axis * side * size * 0.53 + wing * size * (0.29 * crest - 0.1)
			out.append(VoxelShape.cube(seam, step * 0.68, GOLD if i == n - 1 else LILAC, 0.6 + power))
	for i in 4:
		var arm := axis.rotated(UP, i * PI * 0.5)
		for j in 3:
			var foot := at + arm * step * (1.1 + j) + UP * step * (0.71 - j * 0.18)
			out.append(VoxelShape.cube(foot, step * (1.33 - j * 0.22), EDGE, 0.05))
			if j == 2:
				out.append(VoxelShape.cube(foot + UP * step * 0.58, step * 0.55, GOLD, 0.64 + 0.16 * sin(t * 4.0 + i)))


static func _shade(out: Array, a: Vector3, b: Vector3, load_: float, t: float, body: bool) -> void:
	var d := (b - a).slide(UP)
	var side := d.normalized().cross(UP)
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var n := clampi(ceili(d.length() / 0.106), 5, 34)
	for i in n:
		var u := i / float(n)
		var width := (0.091 + 0.096 * sin(u * PI)) * (1.0 - 0.29 * load_)
		var bend := 0.111 * (1.0 - load_) * sin(PI * u) * sin(4.8 * t + 7.0 * u)
		var p := a.lerp(b, u) + UP * 0.026 + side * bend
		out.append(VoxelShape.cube(p, width * 1.34, INK, 0.015))
		for k: float in [-1.0, 1.0]:
			var edge := p + side * k * width * 0.89
			out.append(VoxelShape.cube(edge, width * 0.79, EDGE if i % 4 == 0 else INK, 0.04))
			if fposmod(u - t * 1.6, 1.0) < 0.25:
				out.append(VoxelShape.cube(edge + UP * 0.075, 0.062, LILAC.lerp(GOLD, load_), 0.92))
	if body:
		for k: float in [-1.0, 1.0]:
			for j in 6:
				var w := a.lerp(b, 0.6 + j * 0.036) + side * k * (0.16 + j * 0.064)
				out.append(VoxelShape.cube(w + UP * 0.04, 0.117, INK, 0.02))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	var turn := t * (0.33 if is_instance_valid(c.court.hud) and c.court.hud.reduce_motion else 1.0)
	for q: Dictionary in c.pins:
		var foot: Vector3 = q.feet
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			foot += (q.f.torso.global_position - foot).slide(UP)
		var power := float(q.load)
		_shade(out, foot, q.at, power, turn, true)
		var drive := smoothstep(0.0, float(c.cfg.hand_s), t - float(q.born))
		_spike(out, q.at, d, lerpf(0.96, 0.61, drive), power, turn)
	for g: Dictionary in c.palms:
		var u := (t - float(g.born)) / float(c.cfg.hand_s)
		var high := 1.38 - smoothstep(0.0, 0.49, u) * 0.65 + 0.29 * smoothstep(0.54, 1.0, u)
		var at: Vector3 = g.at + UP * high
		Hand.far_cubes(out, Hand.facing(at, g.dir), 0.73 * (1.0 - smoothstep(0.77, 1.0, u)), 1.0 - smoothstep(0.5, 1.0, u))
	for a: Vector3 in c.teeth:
		_spike(out, a, d, 0.34 + 0.39 * smoothstep(0.0, float(c.cfg.arm_s), t), 0.3, turn)
	if c.post.is_finite():
		var rise := smoothstep(0.0, float(c.cfg.arm_s), t)
		_spike(out, c.post, d, maxf(0.15, float(c.cfg.post_m) * rise), 0.48, turn)
		if not c.streak.is_empty():
			_shade(out, c.post, c.streak.tip, 0.59, turn, false)
		var surge := (t - float(c.cfg.arm_s)) / 0.34
		if surge >= 0.0 and surge < 1.0:
			for i in 8:
				var bar := d.rotated(UP, TAU * i / 8.0)
				for j in 9:
					var p: Vector3 = c.post + bar * float(c.cfg.root_m) * (j + 1) / 9.0
					out.append(VoxelShape.cube(p + UP * 0.07, 0.235 * (1.0 - surge * 0.81), LILAC if i == j else INK, 0.26))
	if not c.trap.is_empty():
		for side: float in [-1.0, 1.0]:
			for j in 10:
				var p: Vector3 = c.trap.at + d * (j - 4.5) * 0.127 + d.cross(UP) * side * (0.14 + 0.18 * sin(j * 0.51))
				out.append(VoxelShape.cube(p + UP * 0.04, 0.169, INK, 0.02))
				out.append(VoxelShape.cube(p + UP * 0.127, 0.073, GOLD if j == 9 else Hand.MAIN, 0.83))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to if c.pins.is_empty() else c.pins[0].at + UP * 0.64
		var n := clampi(ceili(a.distance_to(b) / 0.13), 8, 142)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			out.append(VoxelShape.cube(p, 0.136, Hand.MAIN if i % 7 else GOLD, 0.76))
	if c.coat > 0.0 and is_instance_valid(c.source):
		var foot: Vector3 = c.feet_point()
		for s: float in [-1.0, 1.0]:
			var at := foot - d * 0.42 + d.cross(UP) * s * (0.45 + 0.075 * sin(turn * 3.3))
			_shade(out, foot, at, 0.25, turn, false)
			Hand.far_cubes(out, Hand.facing(at + UP * 0.22, d), 0.39, 0.43, 0.92, s < 0.0)
