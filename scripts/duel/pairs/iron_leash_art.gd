extends RefCounted
const Hand := preload("res://scripts/duel/pairs/iron_hand_art.gd")
const UP := Vector3.UP
const STEEL := Color("9fb3c8")
const VIOLET := Hand.VIOLET
const PEARL := Hand.PEARL
const BLUE := Color("5ad9ff")
const DARK := Color("243853")
const GOLD := Color("e3ae4e")


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[STEEL, VIOLET, BLUE], "cold":[PEARL, DARK], "emit":0.49, "size":0.057,
		"fill":0.14, "climb_s":0.12, "burn_s":0.19, "linger_s":0.63, "top":0.8}


static func clamp_art(out: Array, at: Vector3, d: Vector3, size: float, t: float, flat := false) -> void:
	var r := d.cross(UP).normalized() if absf(d.y) < 0.98 else Vector3.RIGHT
	var u := r.cross(d)
	var axis := d if flat else u
	var unit := size * 0.171
	for j in 7:
		out.append(VoxelShape.cube(at + (r * (j - 3.0) - axis * 2.7) * unit, unit * 1.18, DARK if j % 2 else STEEL, 0.12))
	for side in [-1,1]:
		for j in 6:
			var p := at + (r * 2.91 * float(side) + axis * (j - 1.87)) * unit
			var shade := STEEL if j < 3 else (GOLD if j == 3 else (BLUE if side > 0 else VIOLET))
			out.append(VoxelShape.cube(p, unit * 1.62, shade, 0.12 if j < 4 else 0.93))
			if j == 5:
				out.append(VoxelShape.cube(p + axis * unit, unit * (0.95 + 0.17 * sin(t * 9.0)), PEARL, 1.34))


static func lump() -> Array:
	var out := []
	clamp_art(out, Vector3.ZERO, Vector3.FORWARD, 0.155, 0.0)
	return out


static func jet(t: float, speed: float) -> Array:
	var out := []
	clamp_art(out, Vector3.ZERO, Vector3.FORWARD, 0.35, t)
	Hand.palm(out, Vector3.BACK * 0.19, Vector3.FORWARD, 0.41, 0.56 + sin(t * 7.1) * 0.12)
	Hand.tether(out, Vector3.BACK * 0.24, Vector3.BACK * minf(1.1, speed * t), BLUE, t, 0.11)
	return out


static func _magnet(out: Array, at: Vector3, d: Vector3, t: float, size: float) -> void:
	clamp_art(out, at, d, size, t)
	Hand.palm(out, at - UP * size * 0.47, d, size * 1.1, 0.87 + 0.11 * sin(t * 7.1))


static func _rail(out: Array, foot: Vector3, d: Vector3, t: float) -> void:
	for s in [-1, 1]:
		for i in 6:
			var p := foot + UP * 0.053 + d * (0.19 - i * 0.099) + d.cross(UP) * float(s) * i * 0.066
			var hot := (int(t * 12.0) + i) % 6 == 0
			out.append(VoxelShape.cube(p, 0.108, PEARL if hot else BLUE, 1.2 if hot else 0.58))


static func paint(c: Node, out: Array) -> void:
	var now: float = c.age
	var d: Vector3 = c.flat_aim()
	for q: Dictionary in c.rips:
		var u := (now - float(q.born)) / float(c.cfg.hand_s)
		if u <= 1.0:
			var p: Vector3 = q.at.lerp(q.to, u)
			Hand.tether(out, q.at, p, VIOLET, now, 0.07)
			clamp_art(out, p, d, 0.22, now)
	if not c.ray.is_empty():
		Hand.tether(out, c.ray.from, c.ray.to, BLUE, now, 0.083)
		Hand.tether(out, c.ray.from, c.ray.to, VIOLET, now, -0.083)
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.131
		clamp_art(out, at, d, 1.03, now, true)
		_rail(out, at + d * 0.15, d, now)
	if not c.anchor.is_empty():
		_magnet(out, c.anchor.at, d, now, 0.76)
		for i in 4:
			var v := d.rotated(UP, PI * i * 0.5)
			_rail(out, c.anchor.foot + v * 0.95, -v, now)
	for q: Dictionary in c.posts:
		_magnet(out, q.at + UP * 0.045 * sin(now * 6.0 + q.at.x), d, now, 0.47)
		_rail(out, q.foot, d.cross(UP), now)
	if c.coat > 0.0:
		_magnet(out, c.orbit(), d.rotated(UP, now * float(c.cfg.orbit_rad_s)), now, 0.43)
		Hand.tether(out, c.source.torso.global_position, c.orbit(), BLUE, now, 0.083)
	for q: Dictionary in c.leads:
		if c.spec.form != "raise":
			_magnet(out, q.at, d, now, 0.53)
		for side in [-1, 1]:
			Hand.tether(out, q.line, q.at, BLUE, now, 0.145 * float(side))
		if is_instance_valid(q.wand) and not q.arm:
			Hand.tether(out, q.wand.global_position, q.at, VIOLET, now, 0.27)
