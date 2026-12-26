extends RefCounted
## The broad knuckles of an iron hammer. A pair of square brass
## hinges locks around its violet handle when it starts to turn.
const Hand := preload("res://scripts/duel/pairs/iron_hand_art.gd")
const UP := Vector3.UP
const STEEL := Color("9fb3c8")
const VIOLET := Hand.VIOLET
const PEARL := Hand.PEARL
const BLACK := Color("28304d")
const BRASS := Color("e5933b")
const HEAT := Color("ffd36f")


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[STEEL, BLACK, BRASS], "cold":[VIOLET, PEARL], "emit":0.47, "size":0.067,
		"fill":0.14, "climb_s":0.08, "burn_s":0.33, "linger_s":0.66, "top":0.92}


static func hammer(out: Array, at: Vector3, d: Vector3, width: float, t: float, turn := 0.0) -> void:
	var r := (d.cross(UP).normalized() if absf(d.y) < 0.98 else Vector3.RIGHT).rotated(d, turn)
	var u := r.cross(d)
	var step := width * 0.135
	for j in 5:
		var p := at - d * step * (j + 0.8)
		out.append(VoxelShape.cube(p, step * 1.32, BRASS if j == 4 else (VIOLET if j % 2 else BLACK), 0.85 if j % 2 else 0.22))
	for i in range(-3, 4):
		var place := at + r * i * step
		for j in range(-1, 2):
			var color := BLACK if j < 0 else STEEL
			if absi(i) == 2:
				color = BRASS
			elif absi(i) == 3 and j != 0:
				continue
			var p := place + u * j * step
			out.append(VoxelShape.cube(p, step * (1.57 if absi(i) == 3 else 1.16), color, 0.04))
			if j == 0 and absi(i) != 3:
				out.append(VoxelShape.cube(p + d * step * 0.91, step * 0.8, HEAT if absi(i) == 2 else VIOLET, 0.83 + 0.3 * sin(t * 9.1 + i)))
	for s in [-1,1]:
		out.append(VoxelShape.cube(at + d * step * 1.32 + r * step * 2.0 * float(s), step * 0.6, PEARL, 1.53))


static func spent() -> Array:
	var out := []
	hammer(out, Vector3.ZERO, Vector3.FORWARD, 0.19, 0.0)
	return out


static func jet(t: float, speed: float) -> Array:
	var out := []
	hammer(out, Vector3.ZERO, Vector3.FORWARD, 0.52, t, t * 6.4)
	for s in [-1,1]:
		for j in 17:
			var u := j / 17.0
			var theta := (t - u * 0.18) * 6.4
			var side := Vector3(cos(theta), sin(theta), 0.0) * float(s)
			var p := side * 0.212 * (1.0 - u * 0.8) + Vector3.BACK * u * minf(1.32, t * speed)
			out.append(VoxelShape.cube(p, 0.067 - u * 0.035, BRASS if j % 2 else VIOLET, 1.18 - u * 0.94))
	return out


static func _chain(out: Array, a: Vector3, b: Vector3, t: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.127), 2, 28)
	var d := a.direction_to(b)
	var r := d.cross(UP).normalized() if absf(d.y) < 0.98 else Vector3.RIGHT
	for i in n:
		var p := a.lerp(b, (i + 0.5) / n)
		var hot := (i + int(t * 11.2)) % 4 == 0
		var side := r if i % 2 else r.cross(d)
		for j in range(-1, 2):
			out.append(VoxelShape.cube(p + side * j * 0.039, 0.065 if j == 0 else 0.058, HEAT if hot else (STEEL if j != 0 else VIOLET), 1.24 if hot else 0.36))


static func _gauntlet(out: Array, at: Vector3, d: Vector3, width: float, t: float, closed: float) -> void:
	var r := d.cross(UP).normalized()
	Hand.palm(out, at, d, width, closed)
	for j in range(-2, 3):
		var p := at + r * width * j * 0.21 - UP * width * 0.44
		out.append(VoxelShape.cube(p, width * 0.23, STEEL, 0.06))
		out.append(VoxelShape.cube(p - d * width * 0.34, width * 0.26, BRASS, 0.12))
		out.append(VoxelShape.cube(p - d * width * 0.44 - UP * width * 0.12, width * 0.12, PEARL, 0.97))
	hammer(out, at + (UP * 0.18 + d * 0.29) * width, d, width * 0.75, t)


static func _base(out: Array, foot: Vector3, d: Vector3, t: float, scale: float) -> void:
	# Crossed hammer-shaped pivots inset into a raised toothed track.
	var r := d.cross(UP).normalized()
	for s in [-1, 1]:
		var dir := (d + r * float(s)).normalized()
		var at := foot + UP * 0.098 * scale + dir * 0.47 * scale
		hammer(out, at, dir, 0.84 * scale, t, PI * 0.5)
		for i in 8:
			var p := at - dir * (i + 2.0) * 0.115 * scale
			var hot := (int(t * 11.0) + i) % 8 < 2
			out.append(VoxelShape.cube(p, 0.122 * scale, HEAT if hot else BLACK, 1.09 if hot else 0.18))


static func paint(c: Node, out: Array) -> void:
	var d: Vector3 = c.flat_aim()
	var now: float = c.age
	if not c.ray.is_empty():
		Hand.tether(out, c.ray.from, c.ray.to, VIOLET, now, 0.052)
		var mid: Vector3 = c.ray.from.lerp(c.ray.to, fposmod(now / float(c.cfg.beam_step_s), 1.0))
		hammer(out, mid, c.ray.dir, 0.43, now, now * 5.1)
	if not c.trap.is_empty():
		_base(out, c.trap.at, d, now, 1.27)
		hammer(out, c.trap.at + UP * (0.21 + 0.028 * sin(now * 7.0)), UP, 0.47, now, now * 0.79)
	for q: Dictionary in c.rack:
		_base(out, q.foot, d, now, 0.65)
		_chain(out, q.foot + UP * 0.15, q.at - UP * 0.15, now)
		hammer(out, q.at + d * 0.064 * sin(now * 7.5 + q.at.z), d, 0.67, now)
	if not c.fist.is_empty():
		var u := clampf(1.0 - (float(c.fist.get("closing", now + 0.21)) - now) / 0.21, 0.0, 1.0)
		var at: Vector3 = c.fist.at.lerp(c.fist.to, sin(PI * u))
		_base(out, c.fist.foot, d, now, 1.21)
		_chain(out, c.fist.foot, at, now)
		_gauntlet(out, at, d, 0.92, now, 0.3 + u * 0.7)
	if c.coat > 0.0:
		var p: VoxelPart = c.casting_arm()
		if is_instance_valid(p):
			_gauntlet(out, p.global_position + d * 0.16, d, 0.34, now, 0.8)
	for q: Dictionary in c.slugs:
		if not q.link.holds():
			continue
		var n: Vector3 = q.link.out()
		var point: Vector3 = q.link.at()
		hammer(out, point + n * 0.092, -n, 0.36, now)
		if q.spin.is_empty():
			continue
		var pivot: Vector3 = q.spin.pivot + UP * 0.56
		_gauntlet(out, pivot, d, 0.48, now, 0.94)
		_chain(out, pivot, point + n * 0.32, now)
		var history: Array = q.spin.path
		for i in history.size():
			var u := (i + 1.0) / history.size()
			out.append(VoxelShape.cube(history[i], 0.088 * u, VIOLET if i % 2 else HEAT, u * 1.19))
