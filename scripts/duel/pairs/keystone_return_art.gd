extends RefCounted
## A divided arch with its own luminous keystone. The amber stitching
## reverses towards each socket just before the original stone returns.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const Rock := preload("res://scripts/duel/pairs/stone_force_art.gd")
const GOLD := Color("ffbd3e")
const LEMON := Color("fff3ab")
const BRONZE := Color("af6328")
const UP := Vector3.UP


static func missile(t: float, speed: float) -> Array:
	var out := Rock.whole_rock(Vector3.ONE * 0.47)
	for i in 12:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD, i * TAU / 12.0)
		var a := side * 0.274
		Draw.line(out, a, a + Vector3.BACK * (0.13 + 0.16 * (i % 3)), 0.064, LEMON if i % 3 == 0 else GOLD, 0.94)
		for j in 2:
			var u := fposmod(t * 1.85 + j * 0.5 + i * 0.14, 1.0)
			out.append(VoxelShape.cube(a * (1.0 - 0.62 * u) + Vector3.BACK * (0.14 + u * minf(1.39, speed * 0.063)), 0.11 * (1.0 - u), GOLD, 0.8))
	return out


static func _crown(out: Array, a: Vector3, side: Vector3, rise: float, width: float, t: float) -> void:
	for s: int in [-1, 1]:
		var v := a + side * s * width
		for i in 7:
			var u := (i + 1.0) / 7.0
			var d := side * (width * (1.0 - 0.86 * u * u) * s)
			var p := a + d + UP * rise * sin(u * 1.38)
			Draw.line(out, v, p, 0.132, Rock.BROWN if i % 2 == 0 else Rock.CLAY, 0.05)
			Draw.line(out, v - side * s * 0.097, p - side * s * 0.097, 0.057, GOLD, 0.74)
			v = p
	var stone := a + UP * (rise + 0.14 + 0.063 * cos(t * 5.2))
	out.append(VoxelShape.cube(stone, 0.29, BRONZE, 0.08))
	Draw.line(out, stone - UP * 0.25, stone + UP * 0.22, 0.097, LEMON, 0.9)


static func _slab(out: Array, size: Vector3, pose: Transform3D, travel: Vector3, loose: bool) -> void:
	var nx := ceili(size.x / 0.31)
	var ny := ceili(size.y / 0.31)
	var nz := ceili(size.z / 0.31)
	for i in nx:
		for j in ny:
			var horizontal := (i + 0.5) / nx - 0.5
			var vertical := (j + 0.5) / ny - 0.5
			var offset := travel * (0.7 + (i + j) % 3 * 0.25) if loose else Vector3.ZERO
			if loose:
				offset += pose.basis.x * horizontal * 0.72 + UP * vertical * 0.85
			for k in nz:
				if i > 0 and j > 0 and k > 0 and i < nx - 1 and j < ny - 1 and k < nz - 1:
					continue
				var at := pose * (size * Vector3(horizontal, vertical, (k + 0.5) / nz - 0.5))
				var edge := j == ny - 1 or i in [0, nx - 1]
				var colour: Color = Rock.STRATA[(3 * j + 5 * i + k) % 3]
				out.append(VoxelShape.cube(at + offset, 0.313 if not loose else 0.236, Rock.LIGHT if edge else colour, 0.04))
				if loose and (i + 3 * j + k) % 5 == 0:
					Draw.line(out, at + offset, at + offset * 0.47, 0.063, GOLD, 0.8)


static func _floor(out: Array, at: Vector3, u: float) -> void:
	for i in 7:
		for j in 7:
			var p := Vector3(i - 3, 0, j - 3) * 0.243
			var offset := p * (u * 0.62) + UP * (0.019 + u * ((i * 7 + j * 3) % 6 - 2) * 0.092)
			var a := at + p + offset
			var gate := i == j or i + j == 6 or i in [0, 6]
			out.append(VoxelShape.cube(a - UP * 0.047, 0.229, GOLD if gate else Rock.DARK, 0.55 if gate else 0.03))
			if gate and u > 0.07:
				Draw.line(out, a, at + p, 0.041, LEMON, 0.91)


static func paint(c: Node, out: Array, quiet: bool) -> void:
	var t := 0.0 if quiet else float(c.age)
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(UP)
	if c.line.is_empty():
		Rock.common(c, out)
	else:
		var mid: Dictionary = c.line[c.line.size() >> 1]
		_crown(out, mid.at + UP * 0.036, side, 1.42, 0.47 if mid.post else float(c.cfg.wall_half_m), t)
		for row: Dictionary in c.line:
			var p: Vector3 = row.at + UP * 0.09
			out.append(VoxelShape.cube(p, 0.23, Rock.LIGHT, 0.18))
			Draw.line(out, p, p + UP * 0.36, 0.079, GOLD, 0.85)
	if is_instance_valid(c.slab) and not c.slab.broken and c.slab.visible:
		var body: Breakable = c.slab
		_slab(out, c.box_size, body.whole_shape.global_transform, Vector3.ZERO, false)
		for s: int in [-1, 1]:
			_crown(out, body.global_position + axis * s * (c.box_size.z * 0.5 + 0.13), side,
				c.box_size.y * 0.84, c.box_size.x * 0.422, t)
	if not c.trap.is_empty():
		_floor(out, c.trap.at, 0.0)
	if not c.pave.is_empty():
		var phase := clampf((float(c.age) - float(c.pave.born)) / (float(c.pave.due) - float(c.pave.born)), 0.0, 1.0)
		_floor(out, c.pave.at, sin(phase * PI) * (0.37 if quiet else 1.0))
	for q: Dictionary in c.loans:
		var a: Vector3 = q.at
		var p: Vector3 = a + q.offset
		if q.piece.is_empty():
			_slab(out, q.size, q.pose, q.offset, true)
		var pulse := clampf(1.0 + (float(c.age) - float(q.due)) * 3.3, 0.0, 1.0)
		Draw.line(out, a, p, 0.041 + pulse * 0.036, GOLD, 0.52 + pulse * 0.41)
		for i in 3:
			var v := side.rotated(UP, i * TAU / 3.0 + t * 0.84)
			var b := p + v * 0.23
			Draw.line(out, b - UP * 0.13, b + UP * 0.13, 0.059, LEMON, 0.87)
			out.append(VoxelShape.cube(a.lerp(p, fposmod(i * 0.33 - t * 1.6, 1.0)), 0.076, LEMON, 0.73))
	for q: Dictionary in c.echoes:
		if not is_instance_valid(q.part):
			continue
		var centre: Vector3 = q.part.to_global(q.local)
		var u := clampf((float(c.age) - float(q.born)) / (float(q.due) - float(q.born)), 0.0, 1.0)
		for i in 7:
			var v := (side * cos(i * 2.4) + UP * sin(i * 2.4)) * 0.27 - (q.d as Vector3) * 0.36
			var p := centre + v * sin(PI * u) * (0.61 if quiet else 1.0)
			out.append(VoxelShape.cube(p, 0.106, Rock.STRATA[i % 3], 0.06))
			Draw.line(out, p, p + v * 0.25, 0.049, GOLD, 0.83)
