extends RefCounted
## A charred spar held across the palm. The spar tumbles end over end,
## but the fire streams backwards in flight and rises from a fallen brand.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const WOOD := [Color("31191c"), Color("874425"), Color("cc7338"), Color("ffc987")]
const FIRE := [Color("fff8b6"), Color("ffca43"), Color("ff781e"), Color("e93c0b")]
const UP := Vector3.UP


static func _tongues(out: Array, at: Vector3, drift: Vector3, t: float, scale: float) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		var side := Vector3(cos(a), 0.0, sin(a))
		var height := (0.49 + 0.13 * sin(t * 10.0 + a * 2.0)) * scale
		for j in 6:
			var u := j / 5.0
			var curl := sin(6.0 * u - t * 11.0 + a)
			var p := at + drift * height * u + side * (0.075 + 0.065 * curl * u) * scale
			out.append(VoxelShape.cube(p, scale * (0.16 - 0.11 * u), FIRE[mini(3, floori(u * 3.5))], 1.5 - 0.5 * u))
		var spark := fposmod(t * 1.8 + k * 0.32, 1.0)
		out.append(VoxelShape.cube(at + (side * 0.18 + drift * spark * 0.95) * scale, scale * 0.066 * (1.0 - spark), FIRE[1], 1.1))


static func _torch(out: Array, at: Vector3, axis: Vector3, drift: Vector3, kind: String, t: float, grip: bool) -> void:
	var ember := kind == "ember"
	var paper := kind == "paper"
	var scale := 0.54 if ember else (0.84 if paper else 1.0)
	if grip:
		var size := 0.55 * scale
		Hand.far_cubes(out, Hand.round_limb(at, axis, Vector3.RIGHT, 0.045, size), size, 0.84)
	var tip := at
	if not ember:
		var cross := axis.cross(Vector3.BACK).normalized()
		for j in range(-5, 6):
			var p := at + axis * (j * 0.091 * scale)
			if paper:
				for k in range(-2, 3):
					out.append(VoxelShape.cube(p + cross * k * 0.083 + axis * 0.037 * cos(k), 0.092, WOOD[3 if j < 3 else 0], 0.0))
			else:
				out.append(VoxelShape.cube(p, 0.124, WOOD[0 if j > 2 else 1], 0.0))
				out.append(VoxelShape.cube(p + cross * 0.073, 0.095, WOOD[2 if j < 3 else 0], 0.0))
			tip = p
		for i in 4:
			out.append(VoxelShape.cube(tip + axis * 0.049 * i + cross * 0.047 * (i % 2), 0.12 - 0.019 * i, FIRE[3 - i], 1.2))
	_tongues(out, tip, drift, t, scale)


static func flying(t: float, _speed: float, kind: String) -> Array:
	var out := []
	_torch(out, Vector3.ZERO, UP.rotated(Vector3.RIGHT, t * 12.0), Vector3.BACK * 1.5, kind, t, true)
	return out


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	for s: Dictionary in c.fallen:
		_torch(out, s.at, Vector3(0.87, 0.0, 0.49), UP, s.kind, t, false)
	for s: Dictionary in c.rack:
		var rise := smoothstep(0.0, float(c.cfg.arm_s), t)
		var at: Vector3 = s.at - UP * (1.0 - rise) * 0.85
		var post: bool = c.spec.form == "raise"
		if post:
			for i in 11:
				out.append(VoxelShape.cube(at - UP * (i * 0.082), 0.15, WOOD[1 if i % 4 else 2], 0.0))
		else:
			at += UP * (0.12 * sin(5.0 * t + at.z))
		_torch(out, at, UP, UP, s.kind, t, true)
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at + UP * 0.045
		for i in range(-4, 5):
			out.append(VoxelShape.cube(foot + Vector3.RIGHT * 0.072 * i, 0.078, WOOD[0] if i < 3 else FIRE[2], 0.7))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		_torch(out, c._shoulder(), UP, UP, c._mantle.kind, t, true)
	if not c._sweep.is_empty():
		var from: Vector3 = c.ev.caster.tip()
		var at: Vector3 = c._sweep.at
		var n := clampi(ceili(at.distance_to(from) * 9.0), 2, 160)
		for i in n:
			var u := i / float(n)
			var p := from.lerp(at, u) + UP * 0.12 * sin(u * PI)
			out.append(VoxelShape.cube(p, 0.085, Hand.RIM if (i - floori(t * 30)) % 7 == 0 else Hand.MAIN, 0.8))
		_torch(out, at - c._sweep.way * 0.44, c._sweep.way, UP, c._sweep.kind, t, true)


static func glows(c: Node) -> Array:
	var lights := []
	for s: Dictionary in (c.fallen + c.rack + ([c._sweep] if not c._sweep.is_empty() else [])).slice(0, 3):
		lights.append({"at": s.at + UP * 0.44, "c": FIRE[2], "e": 1.5 + 0.2 * sin(float(c.age) * 12.0), "r": 2.8})
	return lights
