extends RefCounted
## The pink eye wears white pinions. A puff escapes from the mouth
## against the incoming wind, then a pair of ribs folds around the robe.
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const WHITE := Color("f6fff8")
const TEAL := Color("79dbdf")
const SATIN := Color("4b859f")
const ROSE := Color("ffc2ef")
const UP := Vector3.UP


static func _plume(out: Array, a: Vector3, along: Vector3, up: Vector3, size: float, t: float, n := 11) -> void:
	for i in n:
		var u := i / float(n - 1)
		var h := 0.34 * u * u + (0.05 + u * 0.07) * sin(u * 3.2 + t * 4.28)
		var p := a + size * (along * u + up * h)
		var w := size * (1.36 - u * 0.38) / float(n)
		out.append(VoxelShape.cube(p, w, WHITE, 1.06))
		if i == 0 or i == n - 1 or i % 2:
			continue
		for j in 3:
			var tip := p - (up * 0.074 - along * 0.048) * size * (j + 1) * (1.0 - u * 0.3)
			out.append(VoxelShape.cube(tip, w * (1.0 - j * 0.11), TEAL if j < 2 else SATIN, 0.64))


static func flight(out: Array, t: float, speed: float) -> void:
	for k: float in [-1.0, 1.0]:
		var side := Vector3.RIGHT * k
		_plume(out, side * 0.27, side, UP, 0.253, t, 8)
		for i in 18:
			var u := fposmod(i / 18.0 + t * 3.43, 1.0)
			var p := side * (0.253 + u * 0.174) + UP * sin(t * 14.56 - u * TAU) * u * 0.173
			p += Vector3.BACK * minf(t * speed, 0.873 * u)
			out.append(VoxelShape.cube(p, 0.073 - u * 0.051, WHITE if i % 5 else TEAL, 1.17 - u * 0.58))


static func _breath(out: Array, q: Dictionary, t: float) -> void:
	var f: Fighter = q.f
	if not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	var face := Sight.point(f)
	if not face.is_finite():
		return
	var chest := f.torso.global_position
	var front := f.torso.global_basis.z.slide(UP).normalized()
	var side := front.cross(UP)
	var start := face + front * 0.145 - UP * 0.094
	var u := clampf((t - float(q.born)) / maxf(0.01, float(q.end) - float(q.born)), 0.0, 1.0)
	var amount := 0.59 + 0.41 * sin(PI * u)
	var strength := 1.0 - 0.32 * float(q.reserve)
	for k: float in [1.0, -1.0]:
		for i in 16:
			var v := i / 15.0
			var a := start + front * (v * 0.55 * strength) + side * k * v * 0.123
			a += UP * (0.095 * sin(v * 4.3 - t * 6.92) * v - v * 0.112)
			out.append(VoxelShape.cube(a, (0.072 - 0.045 * v) * amount, WHITE if i % 4 else TEAL, 0.84, 0.82 - v * 0.53))
		for j in 3:
			for i in 9:
				var v := i / 8.0
				var a := chest + side * k * (0.131 + 0.245 * sin(v * PI) * amount)
				a += front * cos(PI * v) * 0.257 + UP * (0.213 - j * 0.142 - sin(PI * v) * 0.082)
				out.append(VoxelShape.cube(a, 0.059 - u * 0.017, TEAL if i % 4 else ROSE, 0.94, 0.84 - u * 0.48))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for q: Dictionary in c.lungs:
		_breath(out, q, t)
	for puff: Dictionary in c.mist:
		var u := clampf((t - float(puff.born)) / float(c.cfg.mist_s), 0.0, 1.0)
		var cross: Vector3 = puff.dir.cross(UP)
		var radius := (0.151 + u * 0.643) * (1.0 if puff.big else 0.65)
		for i in 36:
			var a := i * 2.399
			var p: Vector3 = puff.at.lerp(puff.centre, u * 0.8)
			p += (cross * cos(a) + UP * sin(a)) * radius + puff.dir * u * (0.714 + i * 0.011)
			out.append(VoxelShape.cube(p, 0.117 - u * 0.082, WHITE if i % 3 else TEAL, 1.23 - 0.78 * u, 0.89 - 0.33 * u))
	for k: float in [-1.0, 1.0]:
		if not c.pane.is_empty():
			var span := float(c.pane.r)
			for j in 3:
				var a: Vector3 = c.pane.at + side * k * span * 0.423 - UP * (0.37 + j * 0.214)
				_plume(out, a, side * k, UP, span * (0.462 - 0.057 * j), t + j)
		if c.tower.is_finite():
			var a: Vector3 = c.tower - UP * float(c.gaze.pipe_h) * (1.0 - smoothstep(0.0, float(c.gaze.pipe_s), t))
			for j in 3:
				_plume(out, a + side * k * 0.59 - UP * j * 0.15, side * k, UP, 0.72 - j * 0.147, t + j * 0.25)
		if not c.trap.is_empty():
			for j in 3:
				var a: Vector3 = c.trap.at + UP * 0.051 + side * k * 0.45 + d * (0.309 - 0.22 * j)
				_plume(out, a, side * k, d, 0.674 - 0.107 * j, t + j * 0.2)
		if not c.jet.is_empty():
			for i in 31:
				var u := fposmod(i / 31.0 + t * 2.14, 1.0)
				var a: Vector3 = c.jet.from.lerp(c.jet.to, u) + side * k * 0.22 + UP * sin(u * 21.2 - t * 9.3) * 0.106
				out.append(VoxelShape.cube(a, 0.073, WHITE if i % 3 else TEAL, 0.98))
