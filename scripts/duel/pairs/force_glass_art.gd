extends RefCounted
## Two silhouettes. Tall ivory reliquaries carry a visibly separate
## flame. The reverse order strikes with parallel jaws which flatten
## into the skin, leaving an angular burnt imprint.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const WHITE := Color("fffef3")
const SKY := Color("9feaff")
const EDGE := Color("607fbd")
const GOLD := Color("ffe7a1")
const AMBER := Color("ff9e2e")
const HOT := Color("ff4d16")
const DARK := Color("562638")
const BLACK := Color("301c28")
const IVORY := [WHITE, SKY, EDGE, GOLD]
const FIRE := [WHITE, GOLD, AMBER, HOT]
const UP := Vector3.UP


static func mark(pressed: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[BLACK, AMBER, GOLD] if pressed else [WHITE, SKY, HOT],
		"cold":[BLACK, DARK], "size":0.061, "fill":0.11, "climb_s":0.12, "burn_s":0.21, "linger_s":0.27,
		"emit":0.41 if pressed else 0.73, "top":0.76}


static func _gem(out: Array, at: Vector3, k: float, t: float, full: bool) -> void:
	# Corners of the white envelope stay still. Only the ember turns.
	var tip := at + UP * 0.69 * k
	var base := at - UP * 0.22 * k
	for j in (4 if full else 3):
		var axis := Vector3.RIGHT.rotated(UP, TAU * j / (4.0 if full else 3.0) + 0.34)
		var flank := at + axis * 0.265 * k + UP * 0.107 * k
		Draw.line(out, base, flank, 0.061 * k, WHITE if j % 2 else SKY, 0.85)
		Draw.line(out, flank, tip, 0.061 * k, WHITE if j % 2 else SKY, 0.82)
		out.append(VoxelShape.cube(flank, 0.094 * k, GOLD, 0.59))
	for j in 3:
		for i in 7:
			var u := float(i) / 7.0
			var p := at + Vector3.RIGHT.rotated(UP, t + j * 2.1 + u * 3.37) * k * (1.0 - u) * 0.104
			p += UP * (u * 0.51 - 0.048) * k
			out.append(VoxelShape.cube(p, (0.179 - 0.11 * u) * k, HOT if j == 1 else AMBER, 0.84))
	out.append(VoxelShape.cube(at + UP * 0.064 * k, 0.21 * k, GOLD, 0.87))
	out.append(VoxelShape.cube(tip, k * 0.096, WHITE, 1.02))


static func lantern(t: float, speed: float) -> Array:
	var out := []
	_gem(out, -UP * 0.085, 0.93, t * 6.27, true)
	for j in 4:
		var side := Vector3.RIGHT.rotated(Vector3.BACK, (j + 0.5) * PI * 0.5)
		var a := side * 0.196
		Draw.line(out, a, a * 0.73 + Vector3.BACK * 0.65, 0.053, SKY, 0.78)
		var progress := fposmod(t * speed * 0.22 + j * 0.25, 1.0)
		out.append(VoxelShape.cube(a + Vector3.BACK * (0.24 + progress * 0.68), 0.094 * (1.0 - progress * 0.72), AMBER, 0.76))
	return out


static func press(t: float, _speed: float) -> Array:
	var out := []
	for i in range(-3, 4):
		var z := i * 0.088
		var r := sqrt(maxf(0.001, 0.31 * 0.31 - z * z))
		for j in 17:
			if i < 0 and (j % 4) < 2:
				continue
			var d := Vector3.RIGHT.rotated(Vector3.BACK, j * TAU / 17 + t * 0.87)
			out.append(VoxelShape.cube(Vector3.BACK * z + d * r, 0.102, SKY if j % 4 == 0 else WHITE, 0.72))
		out.append(VoxelShape.cube(Vector3.BACK * z, 0.29, AMBER if i % 2 else HOT, 0.53))
	for j in 4:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, j * PI / 2)
		Draw.line(out, d * 0.411, d * 0.409 + Vector3.BACK * 0.44, 0.103, EDGE, 0.41)
		Draw.line(out, d * 0.406 + Vector3.BACK * 0.46, d * 0.244 + Vector3.BACK * 0.69, 0.091, WHITE, 0.68)
	return out


static func _stamp(out: Array, a: Vector3, axis: Vector3, k: float, glow: float, gold: bool) -> void:
	var dir := axis.normalized() if not axis.is_zero_approx() else Vector3.RIGHT
	var side := dir.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var y := side.cross(dir)
	for i in 4:
		var d := side.rotated(dir, i * PI * 0.5)
		var cross_ := dir.cross(d)
		var corner := a + (d + cross_) * 0.267 * k
		var edge := corner - d * k * 0.41
		Draw.line(out, corner, edge, 0.086 * k, WHITE if gold else BLACK, glow * 0.65)
		Draw.line(out, edge, edge - cross_ * k * 0.157, 0.083 * k, GOLD if gold else DARK, glow * 0.55)
		Draw.line(out, a + d * k * 0.067, a + d * k * 0.16 + cross_ * k * 0.092, 0.083 * k, AMBER, glow)
	out.append(VoxelShape.cube(a + y * 0.01, k * 0.117, HOT, glow))


static func _pillars(c: Node, out: Array, t: float) -> void:
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP)
	var progress := clampf(float(c.age) / float(c.cfg.arm_s), 0.13, 1.0)
	for q: Dictionary in c.line:
		var a: Vector3 = q.at + UP * 0.087
		var h := progress * (2.36 if q.post else 1.69)
		if c.pressed:
			for j in [-1, 1]:
				var axis: Vector3 = side * float(j)
				var foot := a + axis * 0.362
				var end := foot + UP * h
				Draw.line(out, foot, end, 0.109, EDGE, 0.38)
				Draw.line(out, end, end - axis * 0.21, 0.121, WHITE, 0.75)
				Draw.line(out, foot, foot - axis * 0.21, 0.121, WHITE, 0.75)
			_stamp(out, a + UP * h * 0.59, forward, 0.99, 0.83, true)
			if q.post:
				for j in 4:
					var d := side.rotated(UP, j * PI / 2)
					var b := a + d * 1.81
					Draw.line(out, a, b, 0.11, EDGE)
					Draw.line(out, b, b + d.cross(UP) * 0.49, 0.1, AMBER, 0.47)
					_stamp(out, a + UP * h * 0.75 + d * (0.39 + 0.09 * cos(t)), d, 0.89, 0.69, true)
		else:
			var tip := a + UP * h
			for j in [-1, 1]:
				var axis: Vector3 = side * float(j)
				var angle := a + axis * 0.392 + UP * h * 0.46
				Draw.line(out, a, angle, 0.092, WHITE, 0.61)
				Draw.line(out, angle, tip, 0.092, SKY, 0.83)
			_gem(out, a + UP * h * 0.39, 1.21 * progress, t + a.x, false)
			if q.post:
				for j in 6:
					var d := side.rotated(UP, j * TAU / 6)
					Draw.line(out, a + d * 0.18, a + d * 1.72, 0.093, AMBER, 0.48)
					_gem(out, a + d * 1.72 + UP * 0.13, 0.59, t + j, false)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.071
		if c.pressed:
			_stamp(out, a, UP, 2.32, 0.55, true)
		for j in (4 if c.pressed else 3):
			var d := side.rotated(UP, j * TAU / (4.0 if c.pressed else 3.0))
			var b := a + d * 0.98
			Draw.line(out, a + d * 0.2, b, 0.101, DARK if c.pressed else HOT, 0.52)
			Draw.line(out, b, b - d * 0.25 + d.cross(UP) * 0.33, 0.092, WHITE, 0.73)
			if c.age > c.trap.arm:
				if c.pressed:
					Draw.line(out, b, b + UP * 0.3, 0.09, AMBER, 0.55)
				else:
					_gem(out, b + UP * 0.09, 0.39, t + j, false)


static func _fields(c: Node, out: Array, t: float) -> void:
	_pillars(c, out, t)
	for q: Dictionary in c.flashes:
		var u := clampf((float(c.age) - float(q.born)) / 0.44, 0.0, 1.0)
		var n := 8 if q.cone else 14
		var half := deg_to_rad(float(c.cfg.half_deg)) if q.cone else PI
		for j in n:
			var d := (q.dir as Vector3).rotated(UP, lerpf(-half, half, float(j) / (n - 1 if q.cone else n)))
			var a: Vector3 = q.at + d * float(q.r) * sqrt(u)
			if c.pressed:
				_stamp(out, a, d, 0.9 - u * 0.49, 0.81 - u * 0.55, true)
			else:
				_gem(out, a + UP * sin(u * PI) * 0.23, 0.85 - u * 0.62, t + j, false)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var d: Vector3 = c.jet.dir
		var side := d.cross(UP).normalized()
		var n := clampi(ceili(a.distance_to(b) / 0.108), 1, 156)
		for i in n:
			var u := float(i) / n
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.118, WHITE if c.pressed else AMBER, 0.83))
			if c.pressed and i % 11 == 3:
				_stamp(out, p, d, 0.73, 0.58, true)
			elif not c.pressed:
				for j in [-1, 1]:
					out.append(VoxelShape.cube(p + side * float(j) * 0.149, 0.069, SKY, 0.8))
	for q: Dictionary in c.impacts:
		var u := clampf((float(c.age) - float(q.born)) / 0.39, 0.0, 1.0)
		if c.pressed:
			_stamp(out, q.at - q.dir * (0.45 * pow(1.0 - u, 3.0)), q.dir, 1.6 - 0.64 * u, 1.0 - u, true)
		else:
			for j in 5:
				var d := Vector3.RIGHT.rotated(UP, j * TAU / 5)
				var p: Vector3 = q.at + d * u * 0.45 + UP * sin(u * PI) * 0.41
				out.append(VoxelShape.cube(p, 0.14 - u * 0.096, GOLD if j % 2 else SKY, 0.77))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			var hand := p.to_global(Vector3.DOWN * p.half_ext.y)
			if c.pressed:
				_stamp(out, hand, p.global_basis.z, 0.69, 0.74, true)
			else:
				_gem(out, hand + UP * 0.06, 0.64, t, true)


static func seal(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.33 if calm else 4.7)
	_fields(c, out, t)
	for q: Dictionary in c.flames:
		if is_instance_valid(q.p):
			var at: Vector3 = q.p.to_global(q.lp)
			_gem(out, at + UP * 0.13, 0.93, t, true)


static func brand(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.02 if calm else 3.7)
	_fields(c, out, t)
	for q: Dictionary in c.prints:
		if is_instance_valid(q.p):
			var u := clampf((float(c.age) - float(q.born)) / float(c.cfg.after_s), 0.0, 1.0)
			var axis: Vector3 = (q.p.global_basis * q.normal).normalized()
			_stamp(out, q.p.to_global(q.lp) + axis * 0.054, axis, 0.89 - 0.35 * u, 1.0 - 0.91 * u, false)
	for q: Dictionary in c.plates:
		if is_instance_valid(q.p):
			var axis: Vector3 = (q.p.global_basis * q.normal).normalized()
			var at: Vector3 = q.p.to_global(q.ad.pts[q.ci]) + axis * 0.068
			_stamp(out, at, axis, 0.74, 0.64, true)
			for j in 5:
				var u := fposmod(t * 0.34 + float(j) / 5.0, 1.0)
				out.append(VoxelShape.cube(at + UP * u * 0.51, 0.08 - 0.06 * u, GOLD, 0.88))
