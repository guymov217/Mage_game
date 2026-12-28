extends RefCounted
## The bowl has low banks of raised white ice, a dark dimple and a
## moving trail on the rider. Downspike puts its weight over the mark.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const UP := Vector3.UP
const LAKE := Color("238ac7")
const SEA := Color("50e6ff")
const WHITE := Color("f7ffff")
const MIST := Color("bdddf8")
const NIGHT := Color("192949")
const VIOLET := Color("9a63eb")
const DEEP := Color("421e67")
const COLD := [LAKE, SEA, MIST, WHITE]


static func coating(sky: bool) -> Dictionary:
	return {"kind":"plaster", "colors":COLD if sky else [WHITE, SEA, VIOLET], "cold":[LAKE, NIGHT],
		"size":0.074, "fill":0.14, "climb_s":0.13, "burn_s":0.24, "linger_s":0.4, "emit":0.72, "top":0.75}


static func tip(c: Node, q: Dictionary) -> Vector3:
	var u := 0.0 if q.lifted else clampf(1.0 - (float(q.due) - float(c.age)) / float(c.cfg.fall_s), 0.0, 1.0)
	return q.at + UP * (float(c.cfg.drop_m) - 1.12) * (1.0 - u * u)


static func _icicle(out: Array, end: Vector3, size: float, held: bool) -> void:
	for i in 11:
		var p := end + UP * (size * 0.101 * i)
		var r := size * (0.039 + 0.022 * i if i < 8 else 0.18 - (i - 8) * 0.031)
		out.append(VoxelShape.cube(p, maxf(size * 0.096, r * 1.41), WHITE if i < 2 else LAKE, 0.61, 1.0, 0.96))
		for k in 3:
			var axis := Vector3.RIGHT.rotated(UP, 0.3 + k * TAU / 3.0)
			var tone := VIOLET if held else (COLD[(k + 1) % 4] as Color)
			out.append(VoxelShape.cube(p + axis * r, 0.116 * size, tone, 0.86, 1.0, 0.9))
	for i in 3:
		var d := Vector3.BACK.rotated(UP, i * TAU / 3.0)
		var fin := end + (UP * 0.92 + d * 0.36) * size
		Draw.line(out, end + UP * (0.62 * size), fin, 0.082 * size, SEA, 1.26)
		out.append(VoxelShape.cube(fin, 0.118 * size, WHITE, 1.42))


static func _shadow(c: Node, out: Array, q: Dictionary, t: float) -> void:
	var point := tip(c, q)
	_icicle(out, point, 1.0, q.lifted)
	if q.lifted:
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP, t + i * TAU / 5.0)
			var p := point + d * 0.33 + UP * 0.26
			Draw.line(out, p, p + UP * 0.34, 0.073, VIOLET, 1.36)
		return
	var a: Vector3 = q.at + UP * 0.053
	var r := float(q.r)
	for i in 12:
		var d := Vector3.BACK.rotated(UP, TAU * i / 12.0)
		var p := a + d * r * 0.84
		Draw.line(out, a - UP * 0.084, p - UP * 0.084, 0.176, NIGHT, 0.05)
		Draw.line(out, a + d * r * 0.36, p, 0.076, LAKE if i % 2 else MIST, 0.64)
		out.append(VoxelShape.cube(p + UP * 0.031, 0.131, SEA, 0.87))
		if i % 2 == 0:
			var edge := p + d * 0.087 + UP * (0.18 + 0.042 * sin(4.0 * t + i))
			Draw.line(out, p, edge, 0.088, WHITE, 0.99)
			out.append(VoxelShape.cube(edge, 0.105, WHITE, 1.36))


static func _bowl(out: Array, a: Vector3, r: float, centre: Vector3, t: float, dry: bool) -> void:
	for j in 4:
		for i in 7:
			var u := (i + 1.0) / 7.0
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 4.0 + u * 1.53 + t * 0.57)
			var p := centre + d * 0.54 * u + UP * (0.093 + u * u * 0.17)
			out.append(VoxelShape.cube(p, 0.145 - u * 0.042, DEEP if i < 4 else VIOLET, 0.53 + u * 0.31))
			if i == 6:
				out.append(VoxelShape.cube(p + UP * 0.071, 0.094, WHITE, 1.21))
	if dry:
		return
	for j in 6:
		var d := Vector3.RIGHT.rotated(UP, j * TAU / 6.0 + 0.14)
		for i in 6:
			var u := i / 5.0
			var axis := d.rotated(UP, (u - 0.5) * 0.69)
			var p := a + axis * (r * (0.81 + 0.051 * sin(PI * u))) + UP * 0.08
			var high := 0.12 + pow(sin(PI * u), 2.0) * minf(0.43, r * 0.18)
			Draw.line(out, p, p + axis * 0.18 + UP * high, 0.142, LAKE if i % 2 else SEA, 0.46)
			out.append(VoxelShape.cube(p + axis * 0.18 + UP * high, 0.15, WHITE, 0.79, 1.0, 0.96))
		var root := centre + d * 0.61 + UP * 0.101
		Draw.line(out, root, a + d * r * 0.79 + UP * 0.11, 0.074, MIST, 0.43)


static func _block(out: Array, q: Dictionary) -> void:
	var a: Vector3 = q.at + UP * 0.045
	var w := float(q.w)
	var h := float(q.h)
	if q.point:
		Ice.spire(out, Transform3D(Basis.IDENTITY, a), h, w, 0.22)
		for j in 3:
			var d := Vector3.FORWARD.rotated(UP, TAU * j / 3.0)
			Draw.line(out, a + d * w * 0.41 + UP * (h * 0.59), a + UP * (h * 0.98), 0.064, WHITE, 1.03)
		return
	var n := ceili(h / 0.16)
	for y in n:
		var u := (y + 0.5) / n
		var base := a + UP * u * h
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			for sign_: int in [-1, 1]:
				var side := axis.cross(UP)
				var v := base + axis * sign_ * (w * 0.5 - 0.08) * (0.81 if axis == Vector3.BACK else 1.0)
				var col: Color = WHITE if y == n - 1 else COLD[(y + sign_ + 5) % 3]
				Draw.line(out, v - side * w * 0.39, v + side * w * 0.39, 0.169, col, 0.31)
		if y % 3 == 1:
			out.append(VoxelShape.cube(base, 0.17, VIOLET, 0.94))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if calm else float(c.age)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.102), 1, 172)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			out.append(VoxelShape.cube(p, 0.098, SEA if c.sky else VIOLET, 0.97))
			if i % 3 == 0:
				out.append(VoxelShape.cube(p + UP * (0.13 * sin(i + 4.1 * t)), 0.061, WHITE, 1.31))
	for q: Dictionary in c.marks:
		if c.sky:
			_shadow(c, out, q, t)
		else:
			_bowl(out, q.at, q.r, q.at, t, false)
	for q: Dictionary in c.posts:
		_block(out, q)
	if c.sky:
		for s: Dictionary in c.locks.values():
			if not is_instance_valid(s.p) or not s.p.is_inside_tree():
				continue
			var p: VoxelPart = s.p
			for i in 11:
				var d := Vector3.BACK.rotated(UP, i * TAU / 11.0)
				var pos := p.to_global(d * maxf(p.half_ext.x, p.half_ext.z) * 1.22 + UP * (0.05 * (i % 3 - 1)))
				out.append(VoxelShape.cube(pos, 0.118, COLD[i % 4], 0.97, 1.0, 1.0))
		for f: Dictionary in c.falls:
			var age := float(c.age) - float(f.born)
			_icicle(out, f.at, 0.91 - 2.7 * age, false)
	else:
		for q: Dictionary in c.fields:
			_bowl(out, q.at, q.r, q.mid, t, q.dry)
		for s: Dictionary in c.swings.values():
			if not is_instance_valid(s.f) or not is_instance_valid(s.f.torso):
				continue
			var axis := (s.v as Vector3).normalized()
			for i in 5:
				var end: Vector3 = s.f.torso.global_position + UP * (0.14 * i - 0.51) + axis.cross(UP) * (0.23 if i % 2 else -0.23)
				Draw.line(out, end, end - axis * (0.59 + 0.13 * sin(t + i)), 0.064, WHITE if i % 2 else VIOLET, 0.71)
	if not c.trap.is_empty():
		for j in 6:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 6.0)
			var p: Vector3 = c.trap.at + UP * 0.057
			Draw.line(out, p + d * 0.11, p + d * 0.51, 0.068, SEA if c.sky else VIOLET, 0.47)
			out.append(VoxelShape.cube(p + d * 0.57, 0.093, WHITE, 0.69))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 6.0 + 1.66 * t)
			var at: Vector3 = c.source.torso.global_position + d * 0.43 + UP * (0.073 * (i % 4) - 0.23)
			if c.sky:
				_icicle(out, at, 0.39, false)
			else:
				Draw.line(out, at, at - d.cross(UP) * 0.29 + UP * 0.15, 0.082, VIOLET, 1.01)
				out.append(VoxelShape.cube(at, 0.13, WHITE, 0.71))
