extends RefCounted
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const UP := Vector3.UP
const MOON := Color("93f1e9")
const GLASS := Color("6090ba")
const MARK := Color("fca852")


static func crescent(out: Array, p: Vector3, face: Vector3, span: float, rot: float) -> void:
	var e := Edge.edge(face, rot)
	for i in range(-9, 10):
		var u := i / 9.0
		var d := p + span * (e * u + face * (0.39 - 0.68 * u * u))
		var size := span * (0.166 - 0.057 * absf(u))
		out.append(VoxelShape.cube(d, size, Hands.IVORY if absf(u) > 0.8 else MOON, 0.91))
		if absf(u) < 0.85:
			out.append(VoxelShape.cube(d - face * size * 0.84, size, GLASS, 0.43))
			if i % 2 == 0:
				out.append(VoxelShape.cube(d - face * size * 1.8, size * 0.66, Hands.BONE, 0.0))


static func flight(t: float, _speed: float) -> Array:
	var out := []
	var d := Vector3.FORWARD
	var side := Vector3.UP.rotated(d, 6.3 * t)
	Rib.bone(out, d * 0.32, -d * 0.69, 0.096)
	crescent(out, d * 0.24, d, 0.43, 6.3 * t)
	for i in 13:
		var x := i * 0.096
		var p := -d * x + side.rotated(d, 0.5 * i) * 0.102
		out.append(VoxelShape.cube(p, 0.09 - i * 0.004, MOON if i % 2 else GLASS, 0.48))
	return out


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	if is_instance_valid(c.walker):
		var w: Node = c.walker
		Rib.body(out, w, t, false)
		var dir: Vector3 = w.face
		var sway := dir.cross(UP)
		for sign_: float in [-1.0, 1.0]:
			var swing := float(w.fist) if sign_ > 0 else 0.0
			var p: Vector3 = w.global_position + UP * (1.05 + 0.23 * float(w.breath)) * float(w.growth)
			p += sway * sign_ * (0.62 - 0.25 * (w.curl + swing)) + dir * (0.56 + 0.69 * swing)
			crescent(out, p, dir, 0.48 * float(w.growth), sign_ * (0.78 + 1.56 * w.breath))
		if c.charge > 0.0 and is_instance_valid(c.marked):
			var mark: Vector3 = c.marked.global_position
			for i in range(-3, 4):
				for sign_: float in [-1.0, 1.0]:
					var p := mark + UP * i * 0.058 + sway * sign_ * (0.224 - 0.03 * absf(i))
					out.append(VoxelShape.cube(p, 0.066, MARK if c._ready_cut else MOON, 0.96))
	if is_instance_valid(c.crawler):
		c.crawler.paint(out)
	if c.ground_tooth.is_finite():
		crescent(out, c.ground_tooth + UP * (0.22 + 2.4 * t), UP, 0.52, t * 4.2)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var h := (1.21 + 0.22 * sin(i * 2.1 + 3.5 * t)) * lerpf(0.33, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
		Rib.bone(out, foot, foot + UP * h, 0.125)
		for j in 3:
			var p := foot + UP * (0.26 + j * h * 0.56)
			Rib.bone(out, p - side * 0.18, p + side * 0.18, 0.101)
			crescent(out, p + way * 0.16, way, 0.35, t * 2.36 + i + j)
	if not c.trap.is_empty():
		for sign_: float in [-1.0,1.0]:
			var p: Vector3 = c.trap.at + UP * 0.096 + side * sign_ * 0.36
			crescent(out, p, side * sign_, 0.41, -PI / 6.0)
			Hands.hand(out, p - side * sign_ * 0.29, side * sign_, UP, 0.57, 0.68)
	for e: Dictionary in c.pulses:
		var u := clampf((t - float(e.born)) / float(e.span), 0.0, 1.0)
		for i in 12:
			var d := way.rotated(UP, i * TAU / 12.0 + u * 0.29)
			var p: Vector3 = e.a + d * u * float(e.r)
			Hands.hand(out, p - UP * 0.29, UP, d, 0.76 * (1.0 - u * u), 0.65)
			crescent(out, p, d, 0.32 * (1.0 - u * u), -0.54)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		for i in 14:
			var p := a.lerp(c.jet.to, fposmod(t * 1.93 + i / 14.0, 1.0))
			crescent(out, p, c.jet.dir, 0.24, 5.1 * t + i * 0.06)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				crescent(out, p.global_position, way, 0.24, 1.1 + t)
