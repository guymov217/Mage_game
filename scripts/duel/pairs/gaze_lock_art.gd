extends RefCounted
## Pairs of violet palms frame the jaw. An interrupted thread
## joins both eye positions so the target can find a counter.
const Hand := preload("res://scripts/duel/pairs/iron_hand_art.gd")
const UP := Vector3.UP
const IRIS := Color("8f57f5")
const GOLD := Color("ffc96b")
const DARK := Color("381659")
const PINK := Color("ff64ca")


static func flight(out: Array, t: float) -> void:
	for side: float in [-1.0,1.0]:
		var d := (Vector3.FORWARD - Vector3.RIGHT * 0.47 * side).normalized()
		Hand.palm(out, Vector3.RIGHT * 0.27 * side + Vector3.BACK * 0.14, d, 0.25, 0.56 + 0.27 * cos(t * 8.6), side * 1.13)


static func _clasp(out: Array, p: Vector3, d: Vector3, width: float, shut: float, t: float) -> void:
	var r := d.cross(UP).normalized()
	if r.is_zero_approx():
		r = Vector3.RIGHT
	for side: float in [-1.0,1.0]:
		var palm := p + (r * side * (1.19 - 0.39 * shut) - UP * 0.16) * width
		var facing := (d - r * side * 0.59).normalized()
		Hand.palm(out, palm, facing, width, 0.45 + 0.54 * shut, -side * 1.36)
		var cuff := palm - facing * 0.46 * width
		for j in range(-2,3):
			var pt := cuff + UP * width * 0.206 * j
			out.append(VoxelShape.cube(pt, width * 0.184, GOLD if j % 2 else DARK, 0.44))
		var spark := palm + UP * width * (0.75 + 0.21 * sin(t * 9.4))
		out.append(VoxelShape.cube(spark, width * 0.146, Hand.PEARL, 1.44))


static func _altar(out: Array, at: Vector3, d: Vector3, t: float) -> void:
	var r := d.cross(UP)
	for k: float in [-1.0,1.0]:
		for j in 10:
			var p := at + r * k * (0.49 + absf(j - 4.5) * 0.056) + d * (j - 4.5) * 0.142
			var high := absf(j - 4.5) * 0.052
			out.append(VoxelShape.cube(p + UP * 0.075, 0.146, DARK, 0.0))
			out.append(VoxelShape.cube(p + UP * (0.16 + high), 0.124, GOLD if j % 3 == 0 else IRIS, 0.58))
			if j in [0, 9]:
				Hand.palm(out, p + UP * 0.44, -r * k, 0.34, 0.61 + sin(t * 4.0) * 0.21)


static func paint(c: Node, out: Array) -> void:
	var d: Vector3 = c.flat_aim()
	var t: float = c.age
	if not c.trap.is_empty():
		_altar(out, c.trap.at, d, t)
	if c.tower.is_finite():
		_altar(out, c.tower - UP * float(c.gaze.pipe_h), d, t)
		_clasp(out, c.tower, d, 0.75, 0.52 + 0.47 * sin(t * 4.7), t)
	if not c.pane.is_empty():
		for i in range(-2,3):
			var at: Vector3 = c.pane.at + c.pane.side * float(c.pane.r) * i * 0.37
			_clasp(out, at - UP * 0.52, d, 0.27, 0.47 + 0.41 * sin(t * 4.5 + i), t)
	if not c.jet.is_empty():
		var glint: Vector3 = c.jet.from.lerp(c.jet.to, fposmod(t * 2.14, 1.0))
		_clasp(out, glint, c.jet.dir, 0.26, 0.6, t)
	for g: Dictionary in c.gleams:
		var u := clampf((t - float(g.born)) / float(c.gaze.ease_s), 0.0, 1.0)
		for j in 6:
			var way: Vector3 = g.axis.rotated(UP, float(g.half) * ((j + 0.5) / 3.0 - 1.0))
			Hand.palm(out, g.at + way * float(g.r) * u, way, 0.37, u)
	if c.coat > 0.0 and is_instance_valid(c.source):
		_clasp(out, c.source.torso.global_position + UP * 0.24, d, 0.43, 0.59, t)
	for q: Dictionary in c.links:
		var u := smoothstep(0.0, 0.177, t - float(q.start))
		_clasp(out, q.eye, q.dir, 0.27, u, t)
		var n := clampi(ceili(q.eye.distance_to(q.to) / 0.09), 4, 80)
		for j in n:
			var v := (j + 0.5) / n
			if v > 0.89 or v < 0.09 or (j + int(t * 9.6)) % 5 > 2:
				continue
			var pt: Vector3 = q.eye.lerp(q.to, v) + UP * sin(v * PI) * 0.144
			out.append(VoxelShape.cube(pt, 0.038, PINK if j % 3 else Hand.PEARL, 0.79))
