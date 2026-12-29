extends RefCounted
## Exposed bellows. A long hollow spear and swinging ribs share
## the same mint jets as the recoil of the unarmoured skeleton.
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP


static func flight(t: float, _mps: float) -> Array:
	var out := []
	var forward := Vector3.FORWARD
	for i in 14:
		var p := forward * (0.39 - i * 0.078)
		var turn := UP.rotated(forward, 6.0 * t + i * 0.12)
		var width := minf(0.105, i * 0.022)
		for side: float in [-1.0, 1.0]:
			out.append(VoxelShape.cube(p + turn * width * side, 0.092, Hands.IVORY if i % 3 else Hands.BONE, 0.0))
		out.append(VoxelShape.cube(p, 0.064, Rib.MINT, 0.94))
		if i in [4, 7, 10]:
			for j in 10:
				var d := turn.rotated(forward, j * TAU / 10.0)
				var r := 0.167 + 0.035 * sin(t * 11.0 + i)
				out.append(VoxelShape.cube(p + d * r, 0.078, Hands.BONE, 0.03))
	for i in 18:
		var u := i / 17.0
		var p := -forward * (0.62 + u * 1.22) + UP.rotated(forward, 3.1 * t + 9.2 * u) * u * 0.19
		out.append(VoxelShape.cube(p, 0.105 - 0.066 * u, Rib.WIND[i % 3], 0.89))
	return out


static func _ribs(out: Array, spine: Vector3, way: Vector3, size: float, phase: float) -> void:
	var side := way.cross(UP)
	Rib.bone(out, spine, spine + UP * 1.39 * size, size * 0.12)
	for j in 5:
		var root := spine + UP * (0.45 + 0.254 * j) * size
		for sign_: float in [-1.0, 1.0]:
			for i in 8:
				var a := lerpf(-0.96, 1.18, i / 7.0)
				var x := (0.29 + 0.069 * phase) * cos(a) * sign_
				var arc := side * x + (way * 0.29 - UP * 0.13) * sin(a)
				out.append(VoxelShape.cube(root + arc * size, size * 0.098, Hands.IVORY if i > 0 else Hands.BONE, 0.0))
		out.append(VoxelShape.cube(root + way * 0.17 * size, size * (0.117 + 0.07 * phase), Rib.MINT, 0.66 + phase))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	if is_instance_valid(c.walker):
		var w: Node = c.walker
		Rib.body(out, w, t, Rib.Role.BELLOWS, w.palm)
		if w.air or w.breath > 0.12:
			var head: Vector3 = w.global_position + UP * 1.14
			var axis: Vector3 = w.face
			var length := 1.23 if w.air else 0.54
			for i in 18:
				var u := fposmod(i / 18.0 + t * (2.4 if w.air else -1.86), 1.0)
				var edge := axis.cross(UP) * (0.11 if i % 2 else -0.11)
				var p := head + axis * (0.25 + length * u) + edge * (1.0 + 1.17 * u) + UP * (0.163 * sin(i + t * 3.7))
				out.append(VoxelShape.cube(p, 0.109 * (1.0 - u * u), Rib.MINT, 0.87))
	for e: Dictionary in c.pulses:
		Rib.puff(out, e, t)
		if c.spec.form != "nova" and c.spec.form != "rune":
			continue
		var u := clampf((t - float(e.born)) / float(e.span), 0.0, 1.0)
		var n := 12 if c.spec.form == "nova" else 1
		for i in n:
			var d := way.rotated(UP, TAU * i / n)
			var at: Vector3 = e.a + (d * u * float(e.r) if n > 1 else UP * u)
			Hands.hand(out, at, d if n > 1 else UP, UP if n > 1 else d, 0.86 * (1.0 - u * u), 0.85 * (1.0 - u))
	var rise := lerpf(0.33, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		_ribs(out, foot, way, rise * (1.17 - 0.12 * (i % 2)), 0.57 + 0.42 * sin(t * 4.1 + i * 0.47))
	if c.bare.is_finite():
		_ribs(out, c.bare, way, 0.74 * smoothstep(0.0, float(c.cfg.rise_s), t), 0.63)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := maxi(3, ceili(a.distance_to(b) / 0.087))
		for i in n:
			var u := float(i) / n
			var pipe := a.lerp(b, u)
			out.append(VoxelShape.cube(pipe, 0.105, Rib.WIND[i % 3], 0.76))
			if i % 6 == 2:
				for j in 9:
					var d := side.rotated(c.jet.dir, TAU * j / 9.0 + t * 3.4)
					out.append(VoxelShape.cube(pipe + d * (0.16 + 0.04 * sin(u * 19.0 - t * 7.0)), 0.086, Hands.IVORY, 0.1))
	if not c.trap.is_empty():
		var p: Vector3 = c.trap.at + UP * 0.077
		Hands.hand(out, p - way * 0.35, way, UP, 1.38, 0.13 if t < float(c.trap.arm) else 0.39)
		for i in range(-4, 5):
			out.append(VoxelShape.cube(p + side * i * 0.086 - way * 0.48, 0.094, Rib.MINT, 0.78))
	if c.coat > 0.0 and is_instance_valid(c.source):
		var p: VoxelPart = c.source.torso
		if is_instance_valid(p):
			_ribs(out, p.global_position - UP * 0.51 + way * 0.13, way, 0.61, 0.54 + 0.42 * sin(t * 5.7))
