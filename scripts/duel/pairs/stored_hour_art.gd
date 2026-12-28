extends RefCounted
## Slender flecks orbit inside the brass cage. A hand has fingers, the wind has barbs.

const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Clock := preload("res://scripts/duel/pairs/tide_clock_art.gd")
const SUN := [Color("8a4124"), Color("ef9d39"), Color("ffe899")]
const AIR := [Color("289e9d"), Color("73fdd4"), Color("f5ffed")]
const PALM := [Color("693d9c"), Color("ce94fc"), Color("fff5fe")]
const UP := Vector3.UP


static func stain(hand: bool) -> Dictionary:
	return {"kind": "plaster", "colors": PALM if hand else AIR, "cold": SUN,
		"fill": 0.11, "size": 0.051, "top": 0.79, "climb_s": 0.15,
		"burn_s": 0.34, "linger_s": 0.75, "emit": 0.68}


static func flight(t: float, _speed: float, hand: bool) -> Array:
	var out := []
	Clock.glass(out, Vector3.ZERO, Vector3.RIGHT, 0.16, t)
	if hand:
		Hand.far_cubes(out, Hand.facing(Vector3.FORWARD * 0.12, Vector3.FORWARD), 0.21, 0.67)
	for i in 3:
		for j in 6:
			var arm := Vector3.RIGHT.rotated(Vector3.BACK, TAU * i / 3.0 - j * 0.28 + t * 6.3)
			var at := arm * (0.21 - 0.017 * j) + Vector3.BACK * (0.071 * j - 0.03)
			out.append(VoxelShape.cube(at, 0.078 - j * 0.007, PALM[1] if hand else AIR[1], 1.04))
	return out


static func _barb(out: Array, at: Vector3, d: Vector3, scale_: float, col: Color) -> void:
	var n := d.cross(UP).normalized()
	if n.is_zero_approx():
		n = Vector3.RIGHT
	Clock.edge(out, at - d * scale_, at, scale_ * 0.147, col, 1.03)
	for s: int in [-1, 1]:
		Clock.edge(out, at, at + (n * 0.23 * s - d * 0.37) * scale_, scale_ * 0.144, col, 1.17)


static func _gust(out: Array, mid: Vector3, r: float, t: float, d: Vector3, sealed: bool) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for k in 3:
		var arm := side.rotated(d, k * TAU / 3.0 + 1.13 * t)
		for i in 9:
			var a := arm.rotated(d, i * 0.25) * (0.54 + 0.033 * i)
			var dot_ := mid + (a + d * (i - 4) * 0.086) * r
			out.append(VoxelShape.cube(dot_, (0.051 + i * 0.007) * sqrt(r), SUN[0] if sealed else AIR[i / 3], 0.79))
		_barb(out, mid + arm * r * 0.78 + d * r * 0.54, d, minf(0.56, 0.59 * r), SUN[1] if sealed else AIR[2])


static func _cage(out: Array, mid: Vector3, r: float, t: float, hand: bool, q: Dictionary) -> void:
	for j in 4:
		var radial := Vector3.RIGHT.rotated(UP, j * PI * 0.5 + t * 0.49)
		for i in range(-5, 6):
			var angle := float(i) * 0.286
			var at := mid + (UP * sin(angle) + radial * cos(angle)) * r
			out.append(VoxelShape.cube(at, clampf(0.062 * r, 0.053, 0.097), SUN[2 if i == 0 else 1], 0.81))
	Clock.glass(out, mid + UP * r, Vector3.RIGHT.rotated(UP, t * 0.53), 0.179, t)
	if not hand:
		_gust(out, mid, r, t, q.dir, q.get("sealed", false))


static func paint(out: Array, c: Node) -> void:
	var t := 0.0 if is_instance_valid(c.court.hud) and c.court.hud.reduce_motion else float(c.age)
	var hand: bool = c.is_hand()
	var ink := PALM if hand else AIR
	for site: Dictionary in c.sites:
		var a: Vector3 = site.at + UP * 0.11
		var forward: Vector3 = c.flat_aim()
		var axis := forward.cross(UP)
		if hand:
			# Fingers rise out of the ground ready to catch loose stone.
			var left := (a - (c.sites[c.sites.size() >> 1].at as Vector3)).dot(axis) < 0.0
			var rise := 0.43 + 0.07 * sin(5.0 * t + a.dot(axis))
			var pose := Transform3D(Basis.looking_at(UP, -forward), a + UP * rise)
			Hand.far_cubes(out, pose, 0.55, 0.18 + 0.16 * sin(4.8 * t), 0.93, left)
			Clock.glass(out, a + UP * 0.13, axis, 0.112, t)
		else:
			Clock.glass(out, a + UP * 0.16, axis, 0.15, t)
			for j in 2:
				var drift := 0.08 * sin(t * 5.0 + a.dot(axis) + j)
				_barb(out, a + UP * (0.51 + 0.24 * j + drift) + forward * 0.20, forward, 0.49, ink[j + 1])
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.11
		Clock.glass(out, a + UP * 0.23, c.flat_aim().cross(UP), 0.206, t)
		_barb(out, a + c.flat_aim().cross(UP) * 0.57, c.flat_aim().cross(UP), 0.48, ink[1])
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var centre: Vector3 = c.source.torso.global_position
		for i in 3:
			var a := centre + Vector3.RIGHT.rotated(UP, t * 1.38 + i * TAU / 3.0) * 0.45
			Clock.glass(out, a, UP.cross(a - centre).normalized(), 0.119, t)
	if not c.ray.is_empty():
		Clock.edge(out, c.ray.from, c.ray.to, 0.077, ink[1])
	for q: Dictionary in c.pockets:
		var span: float = q.a.distance_to(q.b)
		var n := clampi(ceili(span * 0.43), 1, 4)
		for j in n:
			var mid: Vector3 = q.a.lerp(q.b, (j + 0.5) / n)
			var r := float(q.r) * ((j + 0.65) / n if q.has("cone") else 1.0)
			_cage(out, mid, r, t + j, hand, q)
		if hand and not c._void:
			for k in 2:
				var arm := Vector3.RIGHT.rotated(UP, k * PI + t * 1.83)
				var mid: Vector3 = q.a.lerp(q.b, 0.24 + 0.52 * k)
				Hand.far_cubes(out, Hand.facing(mid + arm * float(q.r) * 0.81 + UP * 0.33, -arm), 0.47, 0.59 + sin(7.0 * t) * 0.32, 0.88, k == 0)
		for item: Dictionary in q.stock:
			Clock.glass(out, item.where + UP * 0.18, Vector3.RIGHT, 0.081, t)
	for item: Dictionary in c.parcels:
		for j in 6:
			out.append(VoxelShape.cube(item.where - item.dir * 0.084 * j, 0.096 - j * 0.009, PALM[1], 1.18))
	for puff: Dictionary in c.burst_at:
		var fade := (float(c.age) - float(puff.born)) / float(c.cfg.breathe_s)
		for i in 7:
			var arm := Vector3.RIGHT.rotated(UP, TAU * i / 7.0)
			var d: Vector3 = arm if c.spec.form == "nova" else puff.dir
			var at: Vector3 = puff.at + arm * (0.81 + 0.56 * fade) + d * fade * 2.71
			_barb(out, at + UP * sin(float(i)), d, maxf(0.082, 0.63 * (1.0 - fade)), ink[i % 2 + 1])
