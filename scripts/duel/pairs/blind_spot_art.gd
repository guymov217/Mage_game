extends RefCounted
## Two lids taper to pointed corners. A split eyelash fans out to the
## right, and a tiny moving glint crosses the black pupil before a blink.
const ROSE := Color("ff73c8")
const PEARL := Color("ffe2f4")
const LID := Color("91296f")
const INK := Color("180f32")
const EDGE := Color("a098ff")
const MIX := [ROSE, LID, EDGE, INK]
const UP := Vector3.UP


static func _eye(out: Array, mid: Vector3, side: Vector3, rise: Vector3, r: float, time: float, fine := false) -> void:
	var z := side.cross(rise).normalized()
	var blink := 0.06 + 0.94 * smoothstep(0.0, 0.14, absf(fposmod(time, 1.53) - 0.73))
	var y := rise * (0.44 * blink)
	var n := 18 if fine else 11
	var thick := r * 2.35 / n
	for i in range(n + 1):
		var u := float(i) * 2.0 / n - 1.0
		var x := mid + side * r * u
		var arch := y * r * (1.0 - u * u)
		out.append(VoxelShape.cube(x + arch, thick, PEARL if i == n - 3 else ROSE, 0.68))
		out.append(VoxelShape.cube(x - arch, thick, LID if i % 4 else EDGE, 0.32))
		if fine and u > 0.12 and i % 3 == 0:
			for j in 3:
				var lash := x + arch + (side * 0.48 + rise) * thick * (j + 1)
				out.append(VoxelShape.cube(lash, thick * (1.0 - j * 0.23), LID, 0.21))
	var pupil := mid + side * r * sin(time * 3.2) * 0.21
	for i in range(-2, 3):
		var h := sqrt(6.25 - i * i)
		out.append(VoxelShape.cube(pupil + side * r * i * 0.11, r * 0.136, INK, 0.0))
		for j in range(1, ceili(h)):
			for sign_ in [-1, 1]:
				var p: Vector3 = pupil + side * r * i * 0.11 + rise * r * blink * 0.11 * j * sign_
				out.append(VoxelShape.cube(p, r * 0.13, INK if j < 2 else EDGE, 0.09))
	if blink > 0.5:
		for sign_ in [-1, 1]:
			out.append(VoxelShape.cube(pupil + (side + rise) * r * 0.11 + z * r * 0.084 * sign_, r * 0.106, PEARL, 1.35))


static func flight(t: float, speed: float) -> Array:
	var out := []
	_eye(out, Vector3.ZERO, Vector3.RIGHT, UP, 0.32, t + 0.15)
	for j in 3:
		var s := fposmod(t * 2.3 + j / 3.0, 1.0)
		for i in 20:
			var a := TAU * i / 20.0
			var at := Vector3(cos(a), sin(a), 0) * (0.14 + s * 0.21)
			at.z = minf(speed * t, s * 0.51 + 0.08)
			out.append(VoxelShape.cube(at, 0.049 - s * 0.024, ROSE if i % 4 else EDGE, 0.36, 0.82, 0.89))
	return out


static func _ray(out: Array, jet: Dictionary, time: float) -> void:
	var n := clampi(ceili(jet.from.distance_to(jet.to) / 0.072), 3, 223)
	var dir: Vector3 = jet.dir
	var side := dir.cross(UP).normalized() if absf(dir.y) < 0.9 else Vector3.RIGHT
	var rise := side.cross(dir).normalized()
	for i in n:
		var u := float(i) / (n - 1)
		var mid: Vector3 = jet.from.lerp(jet.to, u)
		var h := absf(sin(i * 0.21 - time * 6.0))
		out.append(VoxelShape.cube(mid, 0.083, INK, 0.03))
		var lip := (rise + side * sin(time + u * TAU * 2.0)) * h * 0.095
		out.append(VoxelShape.cube(mid + lip, 0.05, ROSE, 0.68))
		out.append(VoxelShape.cube(mid - lip, 0.05, EDGE, 0.35))


static func paint(c: Node3D, out: Array) -> void:
	var t := float(c.age)
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	if not c.jet.is_empty():
		_ray(out, c.jet, t)
	for s: Dictionary in c.gleams:
		var u := (t - float(s.born)) / float(c.cfg.ease_s)
		for i in 13:
			var way: Vector3 = s.axis.rotated(UP, float(s.half) * (i / 6.0 - 1.0))
			var origin: Vector3 = s.at + way * float(s.r) * u
			var along := way.cross(UP)
			for j in range(-3, 4):
				var a := origin + along * 0.113 * j
				var h := UP * (1.0 - j * j / 9.0) * (0.24 + 0.12 * sin(t * 9.0 + i))
				out.append(VoxelShape.cube(a + h, 0.106 - 0.06 * u, ROSE, 0.45))
				out.append(VoxelShape.cube(a - h, 0.106 - 0.06 * u, INK, 0.08))
	if not c.pane.is_empty():
		var r := float(c.pane.r)
		var at: Vector3 = c.pane.at
		_eye(out, at, side, UP, r, t, true)
		for i in 43:
			var u := i / 21.0 - 1.0
			var p := at + side * r * u
			var lift := 1.0 - u * u
			for j in 5:
				p += UP * 0.107 * lift * (1 if i % 2 else -1)
				out.append(VoxelShape.cube(p + flat * r * 0.14 * lift, 0.101, INK if (i + j) % 6 else LID, 0.09, 0.22, 0.39))
	if not c.trap.is_empty():
		var here: Vector3 = c.trap.at + UP * 0.057
		_eye(out, here, side, flat, minf(1.05, float(c.trap.r) * 0.61), t, true)
		for i in range(-3, 4):
			var p := here + flat * 0.78 + side * 0.13 * i
			out.append(VoxelShape.cube(p + UP * absf(sin(t * 5.0 + i)) * 0.06, 0.09, ROSE, 0.49))
	if c.tower.is_finite():
		var growth := smoothstep(0.0, float(c.cfg.pipe_s), t)
		var at: Vector3 = c.tower - UP * float(c.cfg.pipe_h)
		var top: Vector3 = at + UP * float(c.cfg.pipe_h) * growth
		for j in range(-1, 2):
			for i in 15:
				var u := i / 14.0
				var arc := 0.42 * u * u
				var p := at.lerp(top, u * 0.85) + side * j * arc
				p += flat * sin(u * PI * 2.0 + t) * 0.092
				out.append(VoxelShape.cube(p, 0.153, INK if j else LID, 0.16))
		_eye(out, top + UP * sin(t * 3.0) * 0.08, side, UP, 0.71, t, true)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var pos: Vector3 = c.source.torso.global_position
		for i in 3:
			var way := flat.rotated(UP, i * TAU / 3.0 + t * 1.7)
			_eye(out, pos + way * 0.41, way.cross(UP), UP, 0.21, t + i * 0.19)
	for s: Dictionary in c.vision.viewers.values():
		var f: Fighter = s.f
		if not is_instance_valid(f):
			continue
		var eye: Vector3 = c.brow(f)
		var face: Vector3 = eye.direction_to(c.brow(c.source)).slide(UP).normalized()
		for i in range(-7, 8):
			var p := eye + face * 0.158 + face.cross(UP) * i * 0.027
			p += UP * (0.015 * sin(t * 8.1 + i * 0.57) + i * i * 0.0006)
			out.append(VoxelShape.cube(p, 0.057, INK, 0.04))
			if i % 3 == 0:
				out.append(VoxelShape.cube(p + UP * 0.042, 0.026, ROSE, 0.52))
