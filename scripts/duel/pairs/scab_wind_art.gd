extends RefCounted
## Knotted white streamers, serrated fans and a copper flake that tears
## off the actual limb. The red threads show which edges do the peeling.
const UP := Vector3.UP
const IVORY := [Color("679fbb"), Color("a8e7ea"), Color("fff5da")]
const RED := [Color("491a32"), Color("a52a43"), Color("fd6559")]
const GOLD := Color("ffbc75")


static func _chip(out: Array, at: Vector3, size: float, tint: Color, energy := 0.2) -> void:
	if size > 0.009:
		out.append(VoxelShape.cube(at, size, tint, energy, 0.87, 0.43))


static func _hook(out: Array, at: Vector3, right: Vector3, along: Vector3, scale: float, phase: float) -> void:
	# The outer barb doubles back and a red seam glints below it.
	for j in 13:
		var u := j / 12.0
		var arch := sin(PI * u)
		var p := at + scale * (right * (u - 0.5) + along * (0.37 * arch - 0.14 * u))
		var size := scale * (0.044 + 0.066 * arch)
		_chip(out, p, size, IVORY[2 if j > 3 else 1], 0.37)
		if j > 1 and j < 12:
			_chip(out, p - along * (size + 0.015), size * 0.73, RED[1 + int(sin(phase - j * 0.48) > 0.3)], 0.37)
		if j % 4 == 2:
			_chip(out, p + along * size, size * 0.66, GOLD, 0.53)


static func _lane(out: Array, c: Node, g: Dictionary) -> void:
	var back: float = c.wind.tail(g)
	var dir: Vector3 = g.dir
	var tick: float = g.t
	var branches := 12 if g.ring else (3 if c.spec.form == "burst" else 5)
	for k in branches:
		var x := float(k) / (branches - 1.0)
		var angle := TAU * x * (branches - 1.0) / branches if g.ring else (2.0 * x - 1.0) * float(g.half)
		var tip := minf(c.wind.head(g), c.front_limit(g, angle))
		if tip <= back:
			continue
		var width := maxf(0.11, tip - back)
		var way := dir.rotated(UP, angle).normalized()
		var right := way.cross(UP).normalized()
		var phase := k * 1.59 + tick * 14.5
		var at := (g.from as Vector3) + way * tip + UP * sin(phase) * 0.17
		_hook(out, at, right, way, clampf(tip * 0.28, 0.37, 0.76), phase)
		for j in 14:
			var u := j / 14.0
			var mid := at - way * u * width
			var curl := right * cos(phase - u * 5.6) + UP * sin(phase - u * 5.6)
			var p := mid + curl * (0.053 + 0.24 * u)
			_chip(out, p, 0.09 - 0.062 * u, IVORY[(k + floori(j / 4.0)) % 3], 0.39)
			if j % 3 == 0:
				_chip(out, mid - curl * 0.106, 0.06 - 0.03 * u, RED[2], 0.3)


static func _wing(out: Array, foot: Vector3, right: Vector3, forward: Vector3, t: float, n: int) -> void:
	# Swept vanes leave tall sawtooth gaps. Each vent flares just before
	# the gate can push a crossing opponent.
	var sign_ := 1.0 if n % 2 else -1.0
	var lift := smoothstep(0.0, 0.38, t)
	var phase := t * 5.5 + n * 1.34
	var mast := (1.68 + 0.47 * sign_ + 0.1 * sin(phase)) * lift
	for j in 22:
		var u := j / 21.0
		var arc := right * (0.47 * u * u - 0.11) * sign_
		var flutter := forward * sin(u * 7.1 - phase) * (0.16 * u)
		var p := foot + UP * (u * mast + 0.09) + arc + flutter
		_chip(out, p, 0.121 - 0.054 * u, IVORY[2 if j > 6 else 0], 0.27)
		if j % 5 == 2:
			var size := 0.36 + 0.32 * u
			_hook(out, p, -sign_ * right, UP, size * lift, phase)
			_chip(out, p + UP * 0.12, 0.108, RED[2], 0.67)
		if j < 15:
			_chip(out, p - right * sign_ * 0.11, 0.086, RED[1], 0.18)


static func _vortex(out: Array, at: Vector3, t: float, radius: float) -> void:
	for k in 3:
		for j in 53:
			var u := j / 52.0
			var spin := k * TAU / 3.0 - t * 3.9 + u * 8.6
			var spoke := Vector3(cos(spin), 0.0, sin(spin))
			var reach := lerpf(0.19, radius * 0.74, u * u)
			var p := at + UP * (0.06 + u * 2.09) + spoke * reach
			_chip(out, p, 0.116 - 0.05 * u, IVORY[1 + int(j % 7 <= 3)], 0.32)
			if j % 10 == 0:
				_hook(out, p, spoke.cross(UP), UP, 0.57, spin)
			elif j % 2 == 0:
				_chip(out, p - spoke * 0.14, 0.089, RED[2], 0.35)


static func paint(out: Array, c: Node) -> void:
	var t: float = c.age
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	for g: Dictionary in c.wind.gusts:
		_lane(out, c, g)
	if c.spec.form == "wall":
		for i in c.posts.size():
			_wing(out, c.posts[i], side, aim, t, i)
	elif not c.posts.is_empty():
		_vortex(out, c.posts[0], t, float(c.cfg.raise_m))
	if not c.trap.is_empty():
		# Flat chevrons fold up into a sprung wind trap.
		for k in 3:
			var foot := (c.trap.at as Vector3) + aim * (k - 1) * 0.42 + UP * (0.082 + 0.033 * sin(t * 5.6 - k))
			_hook(out, foot, side, aim, 1.25 - k * 0.19, t * 3.3)
			_chip(out, foot - aim * 0.21, 0.09, GOLD, 0.54)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var pose: Transform3D = c.source.torso.global_transform
		for k in [-1, 1]:
			var at := pose * Vector3(k * 0.41, 0.09 + sin(t * 6.7) * 0.04, 0.0)
			_hook(out, at, UP, pose.basis.x * k, 0.64, t * 4.1)
	for scrap: Dictionary in c.flakes:
		var u := clampf((t - float(scrap.born)) / 0.65, 0.0, 1.0)
		var drift := (scrap.edge as Vector3) * sin(PI * u) * 0.53 + (scrap.dir as Vector3) * u * 0.8
		var p := (scrap.at as Vector3) + drift + UP * (u * 2.7 - u * u * 3.0)
		var axis := side.rotated(aim, u * 11.0)
		for j in 7:
			var spread := j / 6.0 - 0.5
			_chip(out, p + axis * spread * 0.24 + UP * sin(j * 0.8 + u * 6.0) * 0.04,
				(1.0 - u * u) * 0.082, RED[0 if j % 2 == 0 else 1], 0.17)
		_chip(out, p + axis * 0.15, 0.063 * (1.0 - u), GOLD, 0.65)
