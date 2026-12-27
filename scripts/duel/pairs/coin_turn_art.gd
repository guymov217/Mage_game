extends RefCounted
const Hand := preload("res://scripts/duel/pairs/iron_hand_art.gd")
const PINK := Color("ff61c0")
const GILT := Color("ffc444")
const EDGE := Color("fffadc")
const BRONZE := Color("ab5935")
const UP := Vector3.UP


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[BRONZE, GILT, PINK], "cold":[Hand.VIOLET, EDGE], "emit":0.64, "size":0.054,
		"fill":0.13, "climb_s":0.11, "burn_s":0.14, "linger_s":0.44, "top":0.82}


static func _coin(out: Array, at: Vector3, x: Vector3, y: Vector3, r: float, lit: bool) -> void:
	var n := x.cross(y)
	for i in range(-3,4):
		for j in range(-3,4):
			var m := i * i + j * j
			if m > 11:
				continue
			var p := at + (x * i + y * j) * r * 0.284
			var raised := i == 0 or j == 0 or m >= 9
			var color := EDGE if m >= 9 else (GILT if raised else BRONZE)
			out.append(VoxelShape.cube(p, r * (0.367 if raised else 0.314), color, 0.49 if lit else 0.0))
	if not lit:
		return
	for sign_: float in [-1.0,1.0]:
		out.append(VoxelShape.cube(at + n * sign_ * r * 0.195, r * 0.43, PINK, 1.61))
	var glare := at + (x * 0.7 + y * 0.65) * r
	for i in range(-2,3):
		out.append(VoxelShape.cube(glare + y * r * 0.32 * i, r * 0.19, EDGE, 1.86))
		out.append(VoxelShape.cube(glare + x * r * 0.22 * i, r * 0.17, EDGE, 1.83))


static func spent() -> Array:
	var out := []
	_coin(out, Vector3.ZERO, Vector3.RIGHT, UP, 0.102, false)
	return out


static func fly(t: float, speed: float) -> Array:
	var out := []
	_coin(out, Vector3.ZERO, Vector3.RIGHT.rotated(UP, t * 17.2), UP, 0.19, true)
	Hand.palm(out, Vector3.BACK * 0.18, Vector3.FORWARD, 0.37, 0.57)
	Hand.tether(out, Vector3.ZERO, Vector3.BACK * minf(1.18, speed * t), PINK, t, 0.105)
	return out


static func _chute(out: Array, foot: Vector3, d: Vector3, t: float) -> void:
	var r := d.cross(UP)
	for side: float in [-1.0,1.0]:
		for i in 9:
			var u := i / 8.0
			var p := foot + d * (u - 0.5) * 1.29 + r * side * (0.16 + absf(0.5 - u) * 0.76) + UP * 0.074
			var hot := (int(t * 15.7) + i) % 9 == 0
			out.append(VoxelShape.cube(p, 0.134, EDGE if hot else (GILT if i % 3 else Hand.VIOLET), 1.3 if hot else 0.41))
		Hand.palm(out, foot + UP * 0.27 + r * 0.37 * side, -r * side, 0.36, 0.42)
	_coin(out, foot + UP * 0.095, r, d, 0.246, true)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	if not c.trap.is_empty():
		_chute(out, c.trap.at, d, t)
	if not c.ray.is_empty():
		for s: float in [-1.0,1.0]:
			Hand.tether(out, c.ray.from, c.ray.to, PINK if s < 0 else GILT, t, s * 0.114)
	if c.pole.is_finite():
		_chute(out, c.pole, d, t)
		for i in 16:
			var p: Vector3 = c.pole + UP * (i + 0.5) * 0.086
			out.append(VoxelShape.cube(p, 0.143 if i % 4 else 0.192, GILT if i % 4 == 0 else BRONZE, 0.0))
			out.append(VoxelShape.cube(p + d.rotated(UP, t * 3.2 + i * 0.81) * 0.137, 0.064, Hand.VIOLET, 0.69))
	for rip: Dictionary in c.rips:
		var u := (t - float(rip.born)) / float(c.cfg.liquid_s)
		if u < 1.0:
			var p: Vector3 = rip.at.lerp(rip.to, u)
			_coin(out, p, d.cross(UP), UP, 0.142, true)
			Hand.tether(out, rip.at, p, GILT, t, 0.09)
	for q: Dictionary in c.coins:
		if not q.live or not is_instance_valid(q.body):
			continue
		var at: Vector3 = q.body.global_position
		var x: Vector3 = q.body.global_basis.x
		var y: Vector3 = q.body.global_basis.y
		_coin(out, at, x, y, float(c.cfg.coin_r_m), true)
		Hand.palm(out, at - UP * 0.157, d, 0.354, 0.58 + 0.23 * sin(t * 6.0))
		for i in 11:
			var a := TAU * i / 11.0 + t * 4.4
			var p := at + (x * sin(a) + y * cos(a)) * 0.225
			out.append(VoxelShape.cube(p, 0.039, EDGE if i % 3 == 0 else PINK, 1.15))
