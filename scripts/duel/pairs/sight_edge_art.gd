extends RefCounted
## A gold eyelash splits into converging knives. A thin filament
## reaches the actual contact first. The two glints close there.
const UP := Vector3.UP
const GILT := Color("fff096")
const WHITE := Color("fffef2")
const TARNISH := Color("8a456a")
const PINK := Color("ff61c6")


static func lash(out: Array, at: Vector3, r: Vector3, u: Vector3, width: float, turn: float) -> void:
	for side: float in [-1.0,1.0]:
		for i in 8:
			var t := i / 7.0
			var p := at + (r * t * side + u * (t * t * 0.46 + turn)) * width
			out.append(VoxelShape.cube(p, width * (0.169 - t * 0.067), WHITE if i % 3 == 0 else GILT, 1.46))
			if i < 6:
				out.append(VoxelShape.cube(p - u * width * 0.13, width * 0.134, TARNISH, 0.29))
			if i in [3,5,7]:
				out.append(VoxelShape.cube(p + (u + r * side * 0.55) * width * 0.13, width * 0.104, PINK, 1.12))


static func flight(out: Array, t: float) -> void:
	var edge := Vector3.RIGHT.rotated(Vector3.FORWARD, 0.33 + sin(t * 7.32) * 0.246)
	lash(out, Vector3.FORWARD * 0.125, edge, edge.cross(Vector3.FORWARD), 0.47, -0.13)


static func _totem(out: Array, at: Vector3, r: Vector3, d: Vector3, t: float, width: float) -> void:
	for side: float in [-1.0,1.0]:
		for j in 4:
			var p := at + r * width * side * (0.46 + j * 0.126)
			var height := 6 - j
			for i in height:
				var u := i / float(height)
				var point := p + (d * 0.22 * u + UP * (0.07 + i * 0.157)) * width
				out.append(VoxelShape.cube(point, width * 0.147, TARNISH if i % 2 else GILT, 0.53))
			out.append(VoxelShape.cube(p + (d * 0.23 + UP * (0.07 + height * 0.157)) * width, 0.103 * width, PINK, 1.35))
		lash(out, at + d * width * side * 0.32 + UP * width * 0.107, r, d * side, width * 0.7, 0.14 * sin(t * 6.7))


static func _stroke(c: Node, out: Array, q: Dictionary) -> void:
	var eye: Vector3 = q.line.eye
	var end: Vector3 = q.line.to
	var point: Vector3 = q.line.at
	var t: float = c.age
	var d := eye.direction_to(end)
	var r := d.cross(UP).normalized() if absf(d.y) < 0.99 else Vector3.RIGHT
	var rise := r.cross(d)
	var visible := 1.0 if not q.spent else clampf((float(q.until) - t) / float(c.cfg.linger_s), 0.0, 1.0)
	var u := clampf((t - float(q.start)) / (float(q.ready) - float(q.start)), 0.0, 1.0)
	var n := clampi(ceili(eye.distance_to(end) / 0.056), 3, 121)
	for i in n:
		var v := (i + 0.5) / n
		if v < 0.03 or v > 0.91:
			continue
		var lit := absf(u - v) < 0.095
		var p := eye.lerp(end, v)
		out.append(VoxelShape.cube(p, visible * (0.073 if lit else 0.038), WHITE if lit else GILT, 1.47 * visible))
		if i % 3 == 0:
			out.append(VoxelShape.cube(p + rise * 0.075 * sin(v * PI), 0.034 * visible, PINK, 0.81))
	for side: float in [-1.0,1.0]:
		var offset := rise * (0.41 * (1.0 - u) + 0.034) * side
		lash(out, point + offset, r, rise * side, 0.224 * visible, -0.26)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var r := d.cross(UP)
	if c.tower.is_finite():
		_totem(out, c.tower - UP * float(c.gaze.pipe_h), r, d, t, 0.92)
		lash(out, c.tower, r, UP, 0.79, -0.21)
	if not c.trap.is_empty():
		_totem(out, c.trap.at, r, d, t, 0.85)
	if not c.pane.is_empty():
		for i in range(-2,3):
			var p: Vector3 = c.pane.at + r * i * float(c.pane.r) * 0.38
			_totem(out, p - UP * float(c.gaze.wall_h), r, d, t, 0.43)
			lash(out, p + UP * 0.37 * cos(i * 1.36), r, UP, 0.286, 0.0)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side: float in [-1.0,1.0]:
			lash(out, c.source.torso.global_position + UP * 0.13 + r * side * 0.34, r, UP, 0.21, 0.05)
	if not c.jet.is_empty():
		for i in 10:
			var point: Vector3 = c.jet.from.lerp(c.jet.to, fposmod(t * 2.3 + i / 10.0, 1.0))
			lash(out, point, r, UP, 0.2, sin(i + t * 6.1) * 0.33)
	for g: Dictionary in c.gleams:
		var u := clampf((t - float(g.born)) / float(c.gaze.ease_s), 0.0, 1.0)
		for j in 12:
			var way: Vector3 = g.axis.rotated(UP, float(g.half) * ((j + 0.5) / 6.0 - 1.0))
			lash(out, g.at + way * u * float(g.r), way.cross(UP), UP, 0.306, -0.43)
	for q: Dictionary in c.threads:
		_stroke(c, out, q)
