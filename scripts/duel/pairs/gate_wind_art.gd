extends RefCounted
## White forked sails point at the higher receiver. The other order
## has a striped windsock and two tails, both aligned to the real gust.
const Ink := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const DEEP := Color("102941")
const TEAL := Color("00adac")
const BLUE := Color("4dbbe2")
const CREAM := Color("fff8da")
const LIME := Color("bbff90")
const GOLD := Color("ffad51")
const SEA := Color("6cffdf")
const CHIPS := [TEAL, SEA, CREAM, BLUE]


static func pay() -> Dictionary:
	return {"kind":"plaster", "colors":[TEAL, CREAM, SEA], "cold":[DEEP, BLUE],
		"size":0.068, "fill":0.11, "climb_s":0.14, "burn_s":0.17, "linger_s":0.31, "emit":0.76, "top":0.65}


static func _vane(out: Array, p: Vector3, d: Vector3, n: Vector3, k: float, light: Color) -> void:
	var tip := p + d * k * 0.46
	for i: int in [-1,1]:
		var a := p + n * (k * 0.33 * i)
		Ink.line(out, a, tip, k * 0.16, DEEP, 0.14)
		Ink.line(out, a + d * k * 0.11, tip + d * k * 0.11, k * 0.112, light, 1.03)


static func _sail(out: Array, p: Vector3, d: Vector3, k: float, t: float, high: bool) -> void:
	var side := d.cross(UP)
	for i in 24:
		var a := TAU * i / 24.0
		var arm := UP * sin(a) + side * cos(a) * 0.8
		var q := p + k * arm
		out.append(VoxelShape.cube(q, 0.251 * k, DEEP, 0.11))
		out.append(VoxelShape.cube(q - d * 0.126 * k, 0.214 * k, SEA if high else TEAL, 0.96))
		if i % 4 == 0:
			var tip := p + arm * k * 1.38 - d * k * 0.31
			Ink.line(out, q, tip, 0.116 * k, CREAM if high else BLUE, 0.89)
	for i: int in [-1,1]:
		var a := p + side * k * i * 0.64 + UP * k * 0.48
		var b := a + side * k * i * 0.75 + UP * k * (0.84 + 0.09 * sin(t * 6.0))
		Ink.line(out, a, b, k * 0.14, CREAM, 1.14)
		Ink.line(out, a - UP * k * 0.29, b, k * 0.16, BLUE, 0.74)
		for j in 3:
			var q := a.lerp(b, j * 0.33)
			Ink.line(out, q, q - d * k * (0.46 - j * 0.09), k * 0.112, TEAL, 0.72)
	_vane(out, p + UP * k * 0.93, d, side, k * 0.71, GOLD if not high else CREAM)


static func _sock(out: Array, g: Dictionary, t: float) -> void:
	var p: Vector3 = g.exit
	var d: Vector3 = g.dir
	var side := d.cross(UP)
	var k := 0.31 if g.kind == "rune" else 0.48
	for i in 15:
		var a := TAU * i / 15.0
		var x := side * cos(a) + UP * sin(a)
		var root := p + x * k
		out.append(VoxelShape.cube(root, 0.21 * k * 2.0, TEAL, 0.89))
		out.append(VoxelShape.cube(root - d * 0.108, 0.17 * k * 2.0, DEEP, 0.14))
		if i % 3 == 0:
			Ink.line(out, root, root + x * 0.18 - d * 0.19, 0.081, GOLD, 1.04)
	if not g.open:
		_vane(out, p + UP * (k + 0.23), d, side, 0.84, GOLD)
		_vane(out, p + d * 0.61, d, side, 0.56, LIME)
		return
	for lane: int in [-1,1]:
		var last := p + side * k * lane
		for i in 8:
			var wave := sin(t * 7.0 - i * 0.82 + lane) * 0.103
			var q := p + side * lane * (k - 0.024 * i) + UP * wave + d * 0.186 * (i + 1)
			Ink.line(out, last, q, 0.141 - i * 0.007, CREAM if i % 4 < 2 else TEAL, 0.91)
			last = q
		Ink.line(out, last, last + (d + side * lane * 0.36) * 0.33, 0.068, LIME, 1.01)
	for i in 7:
		var x := fposmod(i * 0.38 + 1.76 * t, 1.0)
		var q := p + UP * (k * sin(i * 2.4)) + d * x * (p.distance_to(g.at) + 0.83)
		Ink.line(out, q, q - d * 0.41, 0.059, LIME if i % 3 else CREAM, 0.91)


static func _moving(c: Node, out: Array, t: float) -> void:
	for g: Dictionary in c.wind.gusts:
		var d := (g.dir as Vector3).slide(UP).normalized()
		var n := 13 if g.ring else (5 if g.half > 0.4 else 3)
		var face: float = c.wind.head(g)
		for i in n:
			var a := TAU * i / n if g.ring else float(g.half) * (i * 2.0 / (n - 1) - 1.0)
			var way := d.rotated(UP, a)
			var p: Vector3 = g.from + way * face + UP * (0.19 * sin(t * 5.0 + i * 3.3))
			_vane(out, p, way, UP, 0.47, CREAM)
			Ink.line(out, p, p - way * minf(face, 0.78), 0.061, BLUE, 0.88)
	for q: Dictionary in c.trips:
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var p: Vector3 = q.f.torso.global_position
		var v: Vector3 = q.f.torso.linear_velocity.normalized()
		for i: int in [-1,1]:
			var a: Vector3 = p + (q.dir as Vector3).cross(UP) * 0.38 * i
			Ink.line(out, a, a - v * 0.87 + UP * 0.18, 0.068, SEA, 0.79)


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if calm else float(c.age)
	if c.flank:
		if not c.gates.is_empty():
			var axis: Vector3 = c.flat_aim()
			_sail(out, c.ev.tip + axis * 0.39, axis, 0.18, t, false)
	else:
		_moving(c, out, t)
	for g: Dictionary in c.gates:
		if c.flank:
			_sock(out, g, t)
		elif g.has("f"):
			_sail(out, g.at + UP * 0.99, g.dir, 0.86, t, false)
			_sail(out, g.exit + UP * 0.97, g.dir, 0.87, -t, true)
			_vane(out, g.to + UP * 0.071, g.dir, (g.dir as Vector3).cross(UP), 0.79, SEA)
		else:
			var height := 0.84 if g.kind == "wall" else 1.39
			_sail(out, g.at + UP * height, g.dir, height * 0.73, t, false)
			for j in 3:
				_vane(out, g.at + UP * 0.081 + g.dir * j * 0.31, g.dir, (g.dir as Vector3).cross(UP), 0.67, LIME)
	if not c.trap.is_empty():
		for i in 4:
			var way := Vector3.RIGHT.rotated(UP, PI * 0.5 * i)
			_vane(out, c.trap.at + UP * 0.061 + way * 0.54, -way, way.cross(UP), 0.71, LIME if c.flank else SEA)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 7:
			var way := Vector3.RIGHT.rotated(UP, TAU * i / 7.0 + t * 1.81)
			_vane(out, c.source.torso.global_position + way * 0.41, way.cross(UP), UP, 0.34, LIME if c.flank else SEA)
	for mark: Dictionary in c.air_marks:
		var u := clampf((float(c.age) - float(mark.born)) / (float(mark.last) - float(mark.born)), 0.0, 1.0)
		for i in 9:
			var d: Vector3 = mark.d
			var off := UP * cos(i * 2.4) + d.cross(UP) * sin(i * 2.4)
			var q: Vector3 = mark.b + off * u * 0.44
			if mark.has("smoke"):
				q = (mark.out as Vector3).lerp(mark.b, u) + off * 0.31
				var sucked := (mark.a as Vector3).lerp(c.ev.tip, u) + off * (1.0 - u) * 0.34
				out.append(VoxelShape.cube(sucked, 0.14 - u * 0.09, DEEP if i % 2 else BLUE, 0.26))
			out.append(VoxelShape.cube(q, 0.23 - u * 0.134, DEEP if mark.has("smoke") else SEA, 0.52))
	for hit: Dictionary in c.impacts:
		var p: Vector3 = hit.at + hit.dir * clampf(float(c.age) - float(hit.born), 0.0, 0.31) * 2.4
		_vane(out, p, hit.dir, UP, 0.61, CREAM)
