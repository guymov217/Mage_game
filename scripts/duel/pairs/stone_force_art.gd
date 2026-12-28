extends RefCounted
## Broken basalt with a luminous fault vs one ochre boulder held in
## porcelain hoops. Landed rocks use local cubes on the rubble itself.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const WHITE := Color("fffdf5")
const PEARL := Color("c0e3ff")
const VIOLET := Color("916ee7")
const SLATE := Color("382938")
const DARK := Color("573842")
const BROWN := Color("965139")
const CLAY := Color("bd7341")
const LIGHT := Color("e8ab63")
const DUST := Color("fae5b2")
const STRATA := [DARK, BROWN, CLAY, LIGHT]


static func mark(whole: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[LIGHT, WHITE, VIOLET] if whole else [BROWN, DUST, WHITE],
		"cold":[SLATE, DARK], "size":0.079, "fill":0.13, "climb_s":0.14, "burn_s":0.16, "linger_s":0.32,
		"emit":0.53, "top":0.78}


static func _fissure(out: Array, at: Vector3, axis: Vector3, k: float, t: float) -> void:
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var lift := side.cross(axis)
	var v := at - axis * k * 0.16
	for j in 5:
		var x := (0.14 if j % 2 == 1 else -0.14) * k
		var b := at + lift * (j - 2) * k * 0.178 + axis * k * (0.15 - absf(j - 2.0) * 0.027)
		for s: int in [-1, 1]:
			var delta := side * s * k * (0.185 + 0.034 * cos(t * 13.0)) + side * x * 0.29
			out.append(VoxelShape.cube(b + delta, k * 0.26, STRATA[(j + s + 4) % 4], 0.025))
			out.append(VoxelShape.cube(b + delta - axis * k * 0.22, k * 0.253, DARK if s < 0 else BROWN, 0.0))
		var seam := b + side * x * 0.69 + axis * (k * 0.116)
		Draw.line(out, v, seam, k * 0.103, PEARL if j % 2 else WHITE, 0.98)
		v = seam
	out.append(VoxelShape.cube(at, k * 0.35, WHITE, 1.0))


static func hammer(t: float, speed: float) -> Array:
	var out := []
	_fissure(out, Vector3.ZERO, Vector3.FORWARD, 0.74, t)
	for i in 17:
		var u := fposmod(t * 2.8 + i * 0.119, 1.0)
		var p := Vector3.RIGHT.rotated(Vector3.FORWARD, i * 2.1 + t * 4.0) * (0.22 + u * 0.13)
		p.z += 0.09 + u * minf(1.49, speed * 0.068)
		out.append(VoxelShape.cube(p, 0.093 * (1.0 - u) + 0.014, DUST if i % 3 else WHITE, 0.51))
	return out


static func _hoops(out: Array, at: Vector3, r: float, t: float, light: float) -> void:
	for j in 3:
		var n := Vector3.RIGHT.rotated(UP, t * 1.63 + j * PI / 3.0)
		var v := at + UP * r
		for i in 21:
			var u := TAU * (i + 1) / 21.0
			var p := at + (n * sin(u) + UP * cos(u)) * r
			Draw.line(out, v, p, r * (0.19 if j == 0 else 0.134), WHITE if i % 5 else PEARL, light)
			v = p


static func shell(t: float, _speed: float) -> Array:
	var out := []
	for v: Array in whole_rock(Vector3.ONE * 0.43):
		v[0] = (v[0] as Vector3).rotated(Vector3.RIGHT, t * 3.6)
		out.append(v)
	_hoops(out, Vector3.ZERO, 0.327, t, 0.89)
	for j in 4:
		var p := Vector3.RIGHT.rotated(Vector3.FORWARD, j * PI * 0.5 + t * 3.0)
		Draw.line(out, p * 0.24, p * 0.16 + Vector3.BACK * (0.57 + j * 0.09), 0.051, PEARL, 0.51)
	return out


static func whole_rock(size: Vector3) -> Array:
	var out := []
	var count := 5
	var w := size.x / count
	var high := maxi(3, roundi(size.y / w))
	for y in high:
		var h := (y + 0.5) / high
		for i in count:
			for j in count:
				var corner := absi(i - 2) + absi(j - 2)
				if corner == 4 and (y != 2 or i == j):
					continue
				if (y == high - 1 or y == 0) and corner > 2:
					continue
				if corner <= 1 and y > 0 and y < high - 1:
					continue
				var p := Vector3((i - 2) * w, size.y * (h - 0.5), (j - 2) * w)
				var seam := (i + 2 * j + 5 * y) % 11 == 1
				var color: Color = STRATA[clampi(floori(h * 3.0) + (1 if (j + y) % 3 == 0 else 0), 0, 3)]
				out.append(VoxelShape.cube(p, w * 1.07, DUST if seam else color, 0.043 if seam else 0.0))
	return out


static func slab(out: Array, b: Breakable, size: Vector3, age: float, mute: bool) -> void:
	var dx := ceili(size.x / 0.31)
	var dy := ceili(size.y / 0.31)
	var dz := ceili(size.z / 0.31)
	for i in dx:
		for j in dy:
			for z in dz:
				var x := (i + 0.5) / dx - 0.5
				var y := (j + 0.5) / dy
				var depth := (z + 0.5) / dz - 0.5
				var p := b.to_global(size * Vector3(x, y, depth))
				var edge := j == dy - 1 or i == 0 or i == dx - 1
				var clay: Color = STRATA[(i * 5 + j * 3 + z) % 3]
				out.append(VoxelShape.cube(p, 0.332, LIGHT if edge else clay, 0.012))
	if mute:
		return
	for s: int in [-1, 1]:
		var v := b.to_global(Vector3(-0.31 * size.x, 0.075, s * (size.z * 0.5 + 0.069)))
		for i in 13:
			var u := (i + 1) / 13.0
			var x := size.x * (u * 0.64 - 0.32) + sin(i * 2.7) * 0.12
			var p := b.to_global(Vector3(x, size.y * u, s * (size.z * 0.5 + 0.069)))
			Draw.line(out, v, p, 0.079, WHITE if i % 2 else PEARL, 0.69 + 0.23 * sin(age * 5.7 - u * 8.0))
			if i % 3 == 1:
				Draw.line(out, p, p + b.global_basis.x * 0.23 + UP * 0.25, 0.054, DUST, 0.53)
			v = p


static func _pulse(out: Array, q: Dictionary, u: float) -> void:
	var d: Vector3 = q.d
	var a: Vector3 = q.at
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var lift := side.cross(d)
	if q.mode == "case":
		_hoops(out, a, 0.21 + sin(PI * u) * 0.32, u * 1.65, 1.0 - u)
		return
	if q.mode == "echo":
		var end: Vector3 = q.end
		Draw.line(out, a, a.lerp(end, minf(1.0, u * 3.7)), 0.102, WHITE, 0.93)
		if u < 0.26:
			return
		a = end
		u = (u - 0.26) / 0.74
	if q.mode == "drop":
		_hoops(out, a + UP * 1.25 * (1.0 - u), 0.37, u, 1.0 - u)
		return
	for i in 21:
		var r := sin(PI * 0.62 * u) * (0.59 + 0.14 * sin(7.0 * i))
		var radial := (side * cos(i * 2.4) + lift * sin(i * 2.4)) * r
		var p := a + radial + d * (0.065 + u * (0.41 + i % 3 * 0.19)) - UP * (u * u * 0.47)
		out.append(VoxelShape.cube(p, (1.0 - u) * (0.08 + 0.031 * (i % 4)), WHITE if i % 4 == 0 else DUST, 0.72 - u * 0.65))


static func common(c: Node, out: Array) -> void:
	var t := float(c.age)
	var axis: Vector3 = c.flat_aim()
	for q: Dictionary in c.pulses:
		_pulse(out, q, clampf((t - float(q.born)) / 0.45, 0.0, 1.0))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var side := axis.cross(UP)
		for s: int in [-1, 1]:
			var v := a
			for j in 20:
				var u := float(j + 1) / 20.0
				var p := a.lerp(b, u) + side * s * 0.083 + UP * 0.053 * sin(u * 12.0 + t * 23.0)
				Draw.line(out, v, p, 0.057, PEARL if c.whole else DUST, 0.72)
				v = p
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			var b := p.to_global(-UP * p.half_ext.y)
			if c.whole:
				_hoops(out, b, 0.21, t, 0.8)
				out.append(VoxelShape.cube(b, 0.32, CLAY, 0.06))
			else:
				_fissure(out, b, axis, 0.5, t)
	for q: Dictionary in c.flashes:
		var u := clampf((t - float(q.born)) / 0.44, 0.0, 1.0)
		for i in 11:
			var a := axis.rotated(UP, ((float(i) / 10.0 - 0.5) * 1.72 if q.cone else i * TAU / 11.0))
			var b: Vector3 = q.at + a * u * float(q.r) - UP * (0.3 + 0.31 * sin(i * 5.2))
			Draw.line(out, b, b - a * 0.39, 0.083 * (1.09 - u), PEARL if c.whole else LIGHT, 0.75)
	if not c.trap.is_empty():
		var ready: bool = t > float(c.trap.arm)
		for i in 4:
			var d := axis.rotated(UP, i * PI * 0.5)
			var a: Vector3 = c.trap.at + UP * 0.055 + d * float(c.trap.r) * 0.71
			var lead := a + d * (-0.23 if c.whole else 0.23)
			for s: int in [-1, 1]:
				Draw.line(out, lead, a + d.cross(UP) * 0.29 * s, 0.092, WHITE if ready else CLAY, 0.76 if ready else 0.17)
			Draw.line(out, a, a + d * 0.39, 0.119, SLATE, 0.07)
		if c.whole:
			_hoops(out, c.trap.at + UP * (0.37 + sin(t * 5.0) * 0.053), 0.205, t, 0.68)
		else:
			_fissure(out, c.trap.at + UP * 0.093, UP, 0.53, t)
	for q: Dictionary in c.line:
		var h := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
		var pos: Vector3 = q.at + UP * (0.07 + 0.46 * h)
		if c.whole:
			_hoops(out, pos, 0.29, t, 0.31 + 0.6 * h)
		else:
			_fissure(out, pos, axis, 0.64 + h * 0.21, t)
		Draw.line(out, q.at + UP * 0.04 - axis.cross(UP) * 0.34, q.at + UP * 0.04 + axis.cross(UP) * 0.34, 0.109, DUST, 0.62)


static func bindings(c: Node, out: Array) -> void:
	if not c.train.is_empty():
		var r := float(c.train.r)
		var at: Vector3 = c.train.foot + UP * r
		var d: Vector3 = c.train.dir
		var angle := float(c.train.dist) / r
		for q: Array in whole_rock(Vector3.ONE * (1.56 * r)):
			q[0] = at + (q[0] as Vector3).rotated(UP.cross(d), angle)
			out.append(q)
		_hoops(out, at, r, angle * 0.21, 0.73)
	for q: Dictionary in c.rocks:
		if not is_instance_valid(q.piece):
			continue
		var fade := 1.0 if q.stack else 1.0 - (float(c.age) - float(q.born)) / 0.65
		if fade > 0.0:
			_hoops(out, q.piece.global_position, float(q.size.y) * 0.63, float(c.age), fade * 0.68)
