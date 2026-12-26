extends RefCounted
## Blackened horseshoes, mirror-bright teeth and a little scuttling
## wind-up crab. The chain hangs down even when the arm turns over.
const UP := Vector3.UP
const IRON := [Color("182237"),Color("395273"),Color("7e98b6")]
const BLUE := Color("5aaeff")
const GLINT := Color("dbf6ff")
const EYE := Color("ffc581")


static func dust() -> Dictionary:
	return {"kind":"plaster","colors":[BLUE,GLINT,IRON[0]],"size":0.067,"fill":0.093,"climb_s":0.11,"burn_s":0.19,"linger_s":0.61}


static func _bar(out: Array, a: Vector3, b: Vector3, width: float, color: Color, glow := 0.12) -> void:
	var n := clampi(ceili(a.distance_to(b) / width), 1, 9)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), width * 1.09, color, glow, 0.94, 0.89))


## A horseshoe opens along 'nose', the angular gap shutting when j=0.
static func _jaw(out: Array, hub: Vector3, nose: Vector3, side: Vector3, r: float, j: float, ice := true) -> void:
	for k: int in [-1,1]:
		var flap := side * k
		for i in 8:
			var u := (i + 0.5) * 0.125
			var a := u * (PI - j)
			var point := hub + (flap * sin(a) - nose * cos(a)) * r
			var color: Color = BLUE if ice and i >= 5 else IRON[(i+1)%3]
			out.append(VoxelShape.cube(point, r * 0.49, color, 0.61 if ice and i >= 5 else 0.09, 1.0, 0.91))
			if ice and i in [4,6,7]:
				out.append(VoxelShape.cube(point.lerp(hub, 0.36), r * 0.33, GLINT, 1.13, 1.0, 0.76))
	out.append(VoxelShape.cube(hub - nose * r, r * 0.78, IRON[0], 0.13, 0.91, 0.96))


static func flight(t: float, speed: float, shell: Dictionary) -> Array:
	var out := []
	var front := Vector3.FORWARD
	var axis := UP.rotated(front, t * 7.5)
	_jaw(out, front * 0.15, front, axis, 0.214, 0.53, shell.iced)
	_bar(out, -front * 0.38, front * 0.08, 0.16, IRON[1])
	for i in 16:
		var u := fposmod(t * 2.8 + i / 16.0, 1.0)
		var trail := axis.rotated(front, u * TAU * 1.7) * (0.23 - 0.13 * u)
		var at := trail - front * u * minf(speed * t, 1.7)
		out.append(VoxelShape.cube(at, 0.101 * (1.0 - u), BLUE if shell.iced else IRON[2], 0.86 if shell.iced else 0.11))
	return out


static func _rack(out: Array, e: Dictionary, way: Vector3, t: float, armed: float) -> void:
	var base: Vector3 = e.base
	var side := way.cross(UP)
	var lift := clampf(t / armed, 0.0, 1.0)
	var hub := base.lerp(e.at, lift)
	# The weight hangs inside a forked upright, between two counterweights.
	for k: int in [-1,1]:
		var heel := base + side * k * 0.314
		var shoulder := heel + UP * (hub.y - base.y + 0.488 * lift)
		_bar(out, heel - way * 0.152, heel + way * 0.152, 0.171, IRON[0])
		_bar(out, heel, shoulder, 0.122, IRON[1])
		_bar(out, shoulder, shoulder - side * k * 0.313, 0.135, IRON[2])
		out.append(VoxelShape.cube(shoulder + UP * lift * 0.13, 0.142, BLUE, 0.85))
	_bar(out, hub + UP * 0.22, hub + UP * 0.49, 0.086, BLUE, 0.71)
	_jaw(out, hub, -UP, side, 0.248, 0.83 + 0.38 * sin(t * 4.5 + float(e.index)))


static func _crab(out: Array, c: Dictionary, t: float) -> void:
	var way: Vector3 = c.way
	var side := way.cross(UP)
	var pace := float(c.pace) * 12.3 + t * 3.5
	var at: Vector3 = c.at + UP * (0.254 + 0.035 * absf(sin(pace)))
	for i in 3:
		_bar(out, at - side * 0.217, at + side * 0.217, 0.217 - i * 0.029, IRON[i])
		at += UP * 0.082 - way * 0.049
	for k: int in [-1,1]:
		var edge := side * k
		var eye := at + edge * 0.141 + way * 0.253
		_bar(out, at - UP * 0.086, eye, 0.097, BLUE, 0.88)
		out.append(VoxelShape.cube(eye, 0.141, IRON[0], 0.09, 1.0, 0.86))
		out.append(VoxelShape.cube(eye + way * 0.078, 0.086, EYE, 1.02))
		for i in 3:
			var theta := pace + PI * i + k * 1.57
			var hip := at - UP * 0.181 + edge * 0.195 + way * (i - 1) * 0.162
			var knee := hip + edge * 0.231 + UP * 0.069
			var foot := knee + edge * 0.113 + way * (cos(theta) * 0.109 + (i-1) * 0.153)
			foot.y = float(c.at.y) + 0.081 * maxf(0.0, sin(theta)) + 0.028
			_bar(out, hip, knee, 0.092, IRON[2])
			_bar(out, knee, foot, 0.081, BLUE, 0.57)
			out.append(VoxelShape.cube(foot, 0.086, GLINT, 0.73))
		var wobble := sin(6.2 * t + k)
		var claw := at + way * 0.621 + edge * (0.329 + wobble * 0.039) + UP * (0.082 * wobble)
		_bar(out, at - UP * 0.185 + edge * 0.166, claw - way * 0.17, 0.105, IRON[1])
		_jaw(out, claw, way, (edge + UP * 0.86).normalized(), 0.184, 0.58 + wobble * 0.45)


static func _lock(out: Array, e: Dictionary, t: float) -> void:
	if not e.on.holds():
		return
	var point: Vector3 = e.on.at()
	var normal: Vector3 = e.on.out()
	var part: VoxelPart = e.p
	var axis := part.global_basis.y
	var side := axis.cross(normal).normalized()
	if side.is_zero_approx():
		side = part.global_basis.x
	var u := clampf((t - float(e.born)) * 7.1, 0.0, 1.0)
	var r := 0.108 + minf(0.058, float(e.kg) * 0.023)
	var hub := point + normal * r * 0.59
	_jaw(out, hub, axis, side, r, 1.13 * (1.0 - u))
	var trail := normal * 0.139 + side * 0.058 * sin(t * 8.0)
	for i in 5:
		var v := (i + 1) * 0.2
		var link := hub + trail * v - UP * 0.21 * v * v
		out.append(VoxelShape.cube(link, 0.057, IRON[2] if i%2 else BLUE, 0.31))
	var weight := hub + trail - UP * 0.223
	out.append(VoxelShape.cube(weight, r * 1.23, IRON[0], 0.18, 1.0, 0.93))
	_bar(out, weight + normal * r * 0.59 - side * r * 0.61, weight + normal * r * 0.59 + side * r * 0.61, r * 0.37, BLUE, 0.73)


static func _chain(out: Array, a: Vector3, b: Vector3, t: float, u: float) -> void:
	var way := a.direction_to(b)
	var side := way.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var head := a.lerp(b, minf(u * 3.0, 1.0))
	var n := clampi(ceili(a.distance_to(head) * 6.0), 1, 58)
	for i in n:
		var v := fposmod(i + t * 12.0, n) / n
		var d := side.rotated(way, i * 1.57 + t * 5.0) * (0.057 * (1.0 - v))
		out.append(VoxelShape.cube(a.lerp(head, v) + d, 0.108 * (1.0 - 0.63 * u), BLUE if i%2 else IRON[2], 0.71))
	_jaw(out, head, way, side, 0.164, 1.0 - u)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	for e: Dictionary in c.rack:
		_rack(out, e, way, t, float(c.cfg.arm_s))
	if not c.crab.is_empty():
		_crab(out, c.crab, t)
	if not c.trap.is_empty():
		var base: Vector3 = c.trap.at + UP * 0.073
		for k: int in [-1,1]:
			_jaw(out, base + side * k * 0.254, -side * k, way, 0.238, 0.69 + 0.18 * sin(t * 5.1))
			_bar(out, base + side * k * 0.478, base + side * k * 0.481 + UP * 0.12, 0.119, BLUE, 0.78)
	if not c.ray.is_empty():
		_chain(out, c.ray.from, c.ray.to, t, 0.42 + 0.23 * absf(sin(t * 13.1)))
	for e: Dictionary in c.tracks:
		_chain(out, e.a, e.b, t, (t - float(e.born)) / float(c.cfg.break_s))
	for e: Dictionary in c.broken:
		var u := (t - float(e.born)) / float(c.cfg.break_s)
		for i in 8:
			var v := way.rotated(UP, i * 2.403)
			var at: Vector3 = e.at + v * u * 0.46 + UP * u * (0.64 - 1.18 * u)
			out.append(VoxelShape.cube(at, (1.0 - u) * 0.113, BLUE if i%2 else IRON[2], 0.48))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for hand: Dictionary in c.source.arm.values():
			var p: VoxelPart = hand.fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				_jaw(out, p.to_global(Vector3.DOWN * p.half_ext.y), -p.global_basis.y, p.global_basis.x, 0.128, 0.35 + 0.23 * sin(t * 4.4))
	for e: Dictionary in c.lock.active:
		_lock(out, e, t)
