extends RefCounted
## The lens carries a weight on a short pendulum. A trail of stone
## bootprints and a second, late pendulum follow the affected body.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const UP := Vector3.UP
const OCHRE := Color("db8b52")
const SHALE := Color("514049")
const GOLD := Color("ffcb69")
const GLASS := Color("ff5aa1")
const PEARL := Color("ffeade")


static func _weight(out: Array, at: Vector3, d: Vector3, r: Vector3, size: float, shade: Color) -> void:
	var z := r.cross(d).normalized()
	for i in range(-2,3):
		var n := 2 - absi(i)
		for j in range(-n, n + 1):
			var p := at + (r * i + d * j) * size * 0.188
			var core := absi(i) + absi(j) < 2
			out.append(VoxelShape.cube(p, size * 0.238, shade if core else SHALE, 0.77 if core else 0.14))
	out.append(VoxelShape.cube(at + z * size * 0.126, size * 0.172, PEARL, 1.47))
	out.append(VoxelShape.cube(at - z * size * 0.126, size * 0.172, PEARL, 1.47))


static func _swing(out: Array, at: Vector3, side: Vector3, s: float, t: float, color: Color) -> void:
	var a := 0.79 * sin(t * 8.7)
	var d := side * sin(a) - UP * cos(a)
	for i in 6:
		var p := at + d * (0.132 * i + 0.062) * s
		out.append(VoxelShape.cube(p, 0.097 * s, GOLD if i % 2 else SHALE, 0.52))
	_weight(out, at + d * s * 0.84, UP, side, s * 0.49, color)


static func flight(out: Array, now: float) -> void:
	var r := Vector3.RIGHT.rotated(Vector3.FORWARD, now * 4.11)
	_weight(out, Vector3.FORWARD * 0.152, Vector3.FORWARD.cross(r), r, 0.27, OCHRE)
	for i in 8:
		var way := r.rotated(Vector3.FORWARD, i * TAU / 8.0)
		out.append(VoxelShape.cube(way * 0.262 + Vector3.BACK * 0.057, 0.082, OCHRE if i % 2 else GOLD, 0.66))


static func _plinth(out: Array, at: Vector3, d: Vector3, r: Vector3, s: float, t: float) -> void:
	# Asymmetric steps, pairs of squared pillars and lit inlay.
	for j in range(-3,4):
		var high := 1 + absi(j)
		for i in high:
			var p := at + (r * j + UP * (i + 0.5)) * s * 0.169
			out.append(VoxelShape.cube(p, s * 0.181, SHALE if i % 2 else OCHRE, 0.23))
			if i == high - 1:
				out.append(VoxelShape.cube(p + UP * s * 0.121, s * 0.097, PEARL if absi(j) == int(t * 6.5) % 4 else GLASS, 1.18))
	for k: float in [-1.0,1.0]:
		for i in 5:
			var p := at + (r * 0.51 * k + d * (i - 2.0) * 0.173 + UP * 0.099) * s
			out.append(VoxelShape.cube(p, s * 0.174, OCHRE if i % 2 else GOLD, 0.23))


static func _prints(out: Array, q: Dictionary, d: Vector3, r: Vector3, t: float, life: float) -> void:
	if not is_instance_valid(q.f):
		return
	var at := Sight.point(q.f)
	var effect := Mind.current(q.f)
	if not at.is_finite() or effect == null:
		return
	_swing(out, at + UP * 0.39, r, 0.31, t, GLASS)
	_swing(out, at + UP * 0.39, r, 0.31, t - effect.delay, GOLD)
	for i in q.trail.size():
		var sample: Dictionary = q.trail[i]
		var k := 1.0 - clampf((t - float(sample.t)) / life, 0.0, 0.96)
		if at.distance_to(sample.head) > 0.08:
			_weight(out, sample.head, UP, r, 0.18 * k, GLASS if i % 2 else GOLD)
		if not sample.foot.is_finite():
			continue
		var foot: Vector3 = sample.foot + UP * 0.049 + r * (0.174 if i % 2 else -0.174)
		for j in 4:
			var p := foot + d * (j - 1.3) * 0.074
			out.append(VoxelShape.cube(p, (0.089 if j >= 2 else 0.074) * k, GLASS if i % 2 else OCHRE, k))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var r := d.cross(UP)
	if c.tower.is_finite():
		var foot: Vector3 = c.tower - UP * float(c.gaze.pipe_h)
		_plinth(out, foot, d, r, 1.3, t)
		_swing(out, c.tower, r, 0.89, t, OCHRE)
	if not c.trap.is_empty():
		for k: float in [-1.0,1.0]:
			_plinth(out, c.trap.at + d * k * 0.57, d, r, 0.61, t)
	if not c.pane.is_empty():
		for i in range(-2,3):
			var at: Vector3 = c.pane.at + r * float(c.pane.r) * i * 0.38
			_swing(out, at, r, 0.58, t + i * 0.17, OCHRE)
			_plinth(out, at - UP * float(c.gaze.wall_h), d, r, 0.45, t)
	if not c.jet.is_empty():
		for i in 13:
			var p: Vector3 = c.jet.from.lerp(c.jet.to, fposmod(i / 13.0 + t * 1.51, 1.0))
			p += r * 0.086 * sin(t * 9.0 + i)
			out.append(VoxelShape.cube(p, 0.092 if i % 2 else 0.065, OCHRE if i % 2 else GOLD, 0.67))
	for g: Dictionary in c.gleams:
		var u := clampf((t - float(g.born)) / float(c.gaze.ease_s), 0.0, 1.0)
		for j in 34:
			var way: Vector3 = g.axis.rotated(UP, float(g.half) * ((j + 0.5) / 17.0 - 1.0))
			var point: Vector3 = g.at + way * u * float(g.r) + UP * (0.26 * sin(j * 2.7) - 0.35 * u)
			out.append(VoxelShape.cube(point, 0.116 - u * 0.064, OCHRE if j % 3 else GOLD, 0.77))
	if c.coat > 0.0 and is_instance_valid(c.source):
		_swing(out, c.source.torso.global_position + d * 0.28, r, 0.43, t, OCHRE)
	for q: Dictionary in c.stones:
		_weight(out, q.last, UP, r, 0.37, OCHRE)
		for i in 6:
			var p: Vector3 = q.last.lerp(q.from, i / 6.0)
			out.append(VoxelShape.cube(p, 0.068 - i * 0.007, GLASS if i % 2 else GOLD, 0.88))
	for q: Dictionary in c.echoes:
		_prints(out, q, d, r, t, float(c.cfg.trail_s))
