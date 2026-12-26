extends RefCounted
## A thin incandescent filament turns into six-armed rime. Pale
## side shoots grow outwards while the centre is still warm.
const UP := Vector3.UP
const GOLD := Color("ffb324")
const CREAM := Color("fff39f")
const WHITE := Color("f1ffff")
const ICE := Color("87edef")
const DAWN := Color("3877d1")


static func touch() -> Dictionary:
	return {"kind": "plaster", "colors": [CREAM, GOLD], "cold": [ICE, WHITE],
		"emit": 0.93, "fill": 0.13, "size": 0.06, "climb_s": 0.045, "burn_s": 0.12, "linger_s": 0.54}


static func _flake(out: Array, centre: Vector3, normal: Vector3, span: float, rot: float, grow: float) -> void:
	if grow < 0.05:
		return
	var cross := normal.cross(UP if absf(normal.y) < 0.89 else Vector3.RIGHT).normalized()
	var n := clampi(ceili(span / 0.059), 3, 13)
	var size := span / n
	out.append(VoxelShape.cube(centre, 2.1 * size, CREAM, 1.6))
	for i in 6:
		var ray := cross.rotated(normal, i * TAU / 6.0 + rot)
		for j in range(1, n + 1):
			var u := float(j) / n
			if u > grow:
				break
			var at := centre + ray * span * u
			var tint := WHITE if j == n else (DAWN if j < 3 else ICE)
			out.append(VoxelShape.cube(at, size * 1.18, tint, 0.8, 1.0, 0.9))
			if j == roundi(n * 0.57):
				for side: float in [-1.0, 1.0]:
					var branch := ray.rotated(normal, side * 0.95)
					for k in range(1, ceili(n * 0.35) + 1):
						if (u + float(k) / n) <= grow:
							out.append(VoxelShape.cube(at + branch * size * k, size * 0.94, WHITE, 0.62))


static func _wire(out: Array, a: Vector3, b: Vector3, t: float, cold: float, width: float) -> void:
	var d := a.distance_to(b)
	if d < 0.025:
		return
	var forward := a.direction_to(b)
	var axis := forward.cross(UP if absf(forward.y) < 0.87 else Vector3.RIGHT).normalized()
	var cap := minf(0.14, d * 0.064)
	var prev := a
	var beat := floorf(t * 21.0)
	var n := clampi(ceili(d / 0.34), 4, 32)
	for j in range(1, n + 1):
		var u := float(j) / n
		var next := a.lerp(b, u)
		if j < n:
			next += axis.rotated(forward, sin(beat + j * 3.5) * 4.9) * cap
		var m := clampi(ceili(prev.distance_to(next) / width), 1, 15)
		for i in m:
			var p := prev.lerp(next, float(i) / m)
			var hot := GOLD if j % 3 == 1 else CREAM
			var shade := hot.lerp(WHITE if j % 2 == 1 else ICE, smoothstep(0.19, 1.0, cold + u * 0.59))
			out.append(VoxelShape.cube(p, width * 1.2, shade, 1.52))
		if j % 4 == 2 and cold > 0.31:
			var twig := (axis * sin(j * 3.94) - forward * 0.62).normalized()
			for k in 4:
				out.append(VoxelShape.cube(next + twig * k * width, width * 0.84, ICE, 0.91))
		prev = next


static func _joint(out: Array, q: Dictionary, t: float) -> void:
	var p: VoxelPart = q.p
	var progress := smoothstep(0.0, 0.156, t - float(q.born))
	var normal := (p.global_basis * (q.normal as Vector3)).normalized()
	var at := p.to_global(q.at)
	if normal.is_zero_approx():
		normal = Vector3.FORWARD
	if not q.wet:
		# The small flash at a dry hinge never grows a brittle crown.
		var len_ := 0.12 + 0.046 * sin(51.0 * t)
		_wire(out, at - UP * len_, at + UP * len_, t, 0.15, 0.048)
		return
	_flake(out, at + normal * 0.093, normal, 0.42 if q.stage else 0.285, 0.27, progress)
	var ext := p.half_ext.min(Vector3.ONE * 0.48)
	for j in 11:
		var ray := Vector3.FORWARD.rotated(UP, TAU * j / 11.0)
		for k in 6:
			var v := 2.0 * k / 5.0 - 1.0
			if absf(v) > progress:
				continue
			var pos := p.to_global((ray + UP * v) * ext + ray * 0.023)
			out.append(VoxelShape.cube(pos, 0.072, WHITE if (j + k) % 3 != 0 else ICE, 0.46, 1.0, 0.83))


static func _post(out: Array, foot: Vector3, height: float, facing: Vector3, t: float, rod: bool) -> void:
	var n := maxi(3, ceili(height / 0.095))
	var top := foot + UP * height
	for i in n:
		var offset := i / float(n)
		var p := foot.lerp(top, offset)
		out.append(VoxelShape.cube(p, 0.128, DAWN if i % 3 == 1 else ICE, 0.44, 1.0, 0.81))
	if rod:
		_flake(out, top, facing, 0.77, t * 0.74, 1.0)
		_flake(out, top, facing.cross(UP), 0.46, -t * 1.88, 1.0)
		for j in 4:
			var p := foot + UP * height * 0.25 + facing.rotated(UP, t * 2.6 + TAU * j / 4.0) * 0.51
			_wire(out, p, top, t, 0.58, 0.045)
	else:
		_flake(out, top, facing, 0.36, t, 1.0)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var facing: Vector3 = c.flat_aim()
	for line: Dictionary in c.lines:
		var u := (t - float(line.born)) / float(c.cfg.flash_s)
		var shade := 0.71 if line.link else u
		_wire(out, line.from, line.at, t, shade, 0.063 if line.link else 0.095)
		if not line.link:
			_flake(out, line.at, facing, 0.34 * (1.06 - u), t, 1.0)
	for q: Dictionary in c.frost.joints:
		if is_instance_valid(q.p):
			_joint(out, q, t)
	if c.stakes.size() == 1:
		_post(out, c.stakes[0], float(c.cfg.rod_h) * smoothstep(0.0, float(c.cfg.arm_s), t), facing, t, true)
	elif c.stakes.size() == 2:
		var h := float(c.cfg.fence_h) * smoothstep(0.0, float(c.cfg.arm_s), t)
		for foot: Vector3 in c.stakes:
			_post(out, foot, h, facing, t, false)
		var a: Vector3 = c.stakes[0] + UP * h
		var b: Vector3 = c.stakes[1] + UP * h
		_wire(out, a, b, t, 0.18, 0.065)
		_wire(out, a - UP * h * 0.65, b - UP * h * 0.65, t, 0.96, 0.046)
		for i in 4:
			var u := fposmod(i * 0.25 + t * 0.26, 1.0)
			_flake(out, a.lerp(b, u) - UP * (h * 0.31), facing, 0.23, t * 2.15 + i, 1.0)
	if not c.trap.is_empty():
		var centre: Vector3 = c.trap.at + UP * 0.065
		_flake(out, centre, UP, float(c.trap.r) * 0.86, 0.31, 1.0)
		for j in 3:
			var ray := Vector3.RIGHT.rotated(UP, j * TAU / 3.0 + 0.31)
			_wire(out, centre, centre + ray * float(c.trap.r) * 0.68 + UP * 0.17, t, 0.22, 0.043)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var chest: Vector3 = c.source.torso.global_position
		for j in 5:
			var ray := facing.rotated(UP, TAU * j / 5.0 + t * 1.51)
			var m := chest + ray * 0.42 + UP * sin(3.0 * t + j) * 0.14
			_flake(out, m, ray, 0.19, -t, 1.0)
			_wire(out, chest, m, t, 0.64, 0.045)
