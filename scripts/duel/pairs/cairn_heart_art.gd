extends RefCounted
## Layered river stone, split ribs and a travelling malachite heart.
## The number of articulated ivory arms is the number of bones spent.
const Guard := preload("res://scripts/duel/pairs/ossuary_guard.gd")
const Stone := preload("res://scripts/duel/pairs/stone_force_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const EMERALD := Color("69ffae")
const EYE := Color("dcffbd")
const JADE := Color("218266")
const UP := Vector3.UP


static func _heart(out: Array, at: Vector3, d: Vector3, t: float) -> void:
	var side := d.cross(UP)
	var pulse := 0.24 + 0.026 * sin(t * 6.2)
	out.append(VoxelShape.cube(at, pulse, EMERALD, 1.04))
	for s: int in [-1, 1]:
		var arm := side * s
		Draw.line(out, at + arm * 0.18, at + UP * 0.19, 0.086, JADE, 0.55)
		Draw.line(out, at + arm * 0.18, at - UP * 0.19, 0.086, EYE, 0.72)
		out.append(VoxelShape.cube(at + d * 0.11 + arm * 0.069, 0.085, EYE, 1.16))


static func flight(t: float, speed: float) -> Array:
	var out := Stone.whole_rock(Vector3.ONE * 0.44)
	_heart(out, Vector3.BACK * 0.19, Vector3.BACK, t)
	for i in 16:
		var u := fposmod(t * 1.9 + i * 0.431, 1.0)
		var a := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * i / 16.0 + t * 2.1)
		var p := a * (0.27 - 0.14 * u) + Vector3.BACK * u * minf(speed * 0.063, 1.67)
		Draw.line(out, p, p + Vector3.BACK * (0.1 + u * 0.25), 0.092 * (1.14 - u), EMERALD if i % 3 else Hands.IVORY, 0.76)
	return out


static func _arm(out: Array, shoulder: Vector3, d: Vector3, s: int, pull: float, swing: float, aim: Vector3) -> void:
	var right := d.cross(UP) * s
	var elbow := shoulder + right * (0.28 + 0.11 * pull) - UP * 0.32 - d * pull * 0.19
	var hand := elbow + d * 0.29 + UP * (0.48 * pull - 0.12)
	if aim.is_finite():
		hand = aim
	else:
		hand += d * swing * 0.61
	elbow = elbow.lerp(shoulder.lerp(hand, 0.55), swing)
	for side: int in [-1, 1]:
		var offset := right * side * 0.059
		Draw.line(out, shoulder + offset, elbow + offset, 0.091, Hands.BONE, 0.05)
		Draw.line(out, elbow + offset, hand + offset, 0.087, Hands.IVORY, 0.08)
	out.append(VoxelShape.cube(elbow, 0.196, JADE, 0.24))
	Hands.hand(out, hand, UP + d * swing, d, 0.94, clampf(0.11 + pull + swing, 0.0, 1.0), s)


static func _guardian(c: Node, out: Array, quiet: bool) -> void:
	var g: Guard = c.keeper
	var here: Vector3 = g.global_position
	var d: Vector3 = g.way
	var side := d.cross(UP)
	var size: Vector3 = g.box.size
	var high := size.y
	var right := size.x * 0.5
	var depth := size.z * 0.5
	var t := 0.0 if quiet else float(c.age)
	var wind := 1.0 - float(g.wind) / float(c.cfg.wind_s) if g.wind > 0.0 else 0.0
	var swing := 1.0 - smoothstep(0.0, 0.29, float(c.cfg.retry_s) - float(g.pause)) if g.pause > 0.0 else 0.0
	var stride := sin(float(g.stride)) if not quiet else 0.0
	var steps := maxi(1, ceili(high / 0.24))
	var columns := maxi(3, ceili(size.x / 0.24))
	for i in steps:
		var u := (i + 0.5) / steps
		var centre := here + UP * high * u + d * (swing - wind) * 0.09 * u
		for j in columns:
			var x := (j + 0.5) / columns - 0.5
			if g.walks and u < 0.26 and absf(x) < 0.12:
				continue
			if not g.walks and u > 0.84 and j % 3 == 1 and absf(x) > 0.17:
				continue
			var p := centre + side * size.x * x * (1.0 if u > 0.45 else 0.88)
			if u < 0.28 and g.walks:
				p += d * stride * signf(x) * 0.13
			var n := ceili(size.z / 0.26)
			for z in n:
				if i > 0 and i < steps - 1 and j > 0 and j < columns - 1 and z in range(1, n - 1):
					continue
				var pz := p + d * ((z + 0.5) / n - 0.5) * size.z
				var color: Color = Stone.STRATA[(i * 3 + z + j * 2) % 3]
				out.append(VoxelShape.cube(pz, 0.268, Stone.LIGHT if i == steps - 1 else color, 0.045))
	if high < 0.65:
		return
	var chest := here + UP * high * 0.54 + d * (depth + 0.068)
	_heart(out, chest, d, t)
	var hood := here + UP * high * 0.842 + d * (depth + 0.085)
	out.append(VoxelShape.cube(hood, 0.37, Stone.SLATE, 0.04))
	for s: int in [-1, 1]:
		var eye := hood + side * 0.098 * s + d * 0.186
		out.append(VoxelShape.cube(eye, 0.083, EYE, 1.14))
		Draw.line(out, eye + UP * 0.083, eye + UP * 0.15 + side * 0.11 * s, 0.112, Stone.LIGHT, 0.16)
		var elbow := chest + side * s * right * 0.78 + UP * 0.12
		Draw.line(out, chest + side * 0.14 * s, elbow, 0.078, JADE, 0.45)
		if c.bones.size() > (0 if s < 0 else 1):
			var active := g.stone_palm.is_finite() and s == g.stone_side
			var aim := g.stone_palm if active else Vector3.INF
			var shoulder := elbow
			if active and not g.walks:
				shoulder = g.stone_socket
				Draw.line(out, elbow, shoulder, 0.086, JADE, 0.35)
			_arm(out, shoulder, g.stone_axis if active else d, s, wind if active else 0.0, swing if active else 0.0, aim)
	if c.bones.is_empty() and g.stone_palm.is_finite():
		Draw.line(out, g.stone_socket, g.stone_palm, 0.21, Stone.SLATE, 0.04)
		out.append(VoxelShape.cube(g.stone_palm, 0.296, Stone.LIGHT, 0.08))


static func paint(c: Node, out: Array) -> void:
	var quiet := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if quiet else float(c.age)
	var d: Vector3 = c.flat_aim()
	if not c.line.is_empty():
		var mid: Dictionary = c.line[c.line.size() >> 1]
		for i in c.line.size():
			var site: Vector3 = c.line[i].at
			var h := 1.54 if mid.post else (0.24 if i % 2 else 0.79)
			Draw.line(out, site, site + UP * h, 0.196, Stone.BROWN, 0.05)
			Draw.line(out, site + UP * h, site + UP * (h + 0.21), 0.106, EMERALD, 0.84)
		var centre: Vector3 = mid.at + UP * 1.08
		_heart(out, centre, d, t)
		for s: int in [-1, 1]:
			var dir := d.cross(UP) * s
			Draw.line(out, centre + dir * 0.26, centre + dir * 0.57 + UP * 0.48, 0.148, Stone.LIGHT, 0.19)
	if not c.waited.is_empty():
		_heart(out, c.waited.at + UP * 0.29, d, t)
	if is_instance_valid(c.keeper):
		_guardian(c, out, quiet)
