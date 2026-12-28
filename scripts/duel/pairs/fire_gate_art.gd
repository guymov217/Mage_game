extends RefCounted
## Tiled thresholds of molten stone, a double jade rim and an inverted
## curtain overhead. The reverse uses a vertical, back-lit chimney.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const JADE := Color("00a79e")
const MINT := Color("9afbea")
const DARK := Color("062b3c")
const CINDER := Color("541e20")
const COAL := Color("211c2a")
const RED := Color("dd3115")
const ORANGE := Color("ff8725")
const GOLD := Color("ffe280")
const FIRE := [CINDER, RED, ORANGE, GOLD]


static func coating(rear: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[RED, GOLD, ORANGE] if rear else [JADE, MINT, ORANGE], "cold":[CINDER, COAL],
		"size":0.072, "fill":0.13, "climb_s":0.13, "burn_s":0.18, "linger_s":0.28, "emit":0.84, "top":0.66}


static func rim(out: Array, at: Vector3, normal: Vector3, r: float, t: float, live: bool) -> void:
	var side := Vector3.RIGHT if absf(normal.y) > 0.9 else normal.cross(UP).normalized()
	var across := side.cross(normal)
	var steps := 21 if r < 0.57 else 32
	var size := r * TAU / steps
	for i in steps:
		var a := TAU * i / steps + t * 0.54
		var d := side * cos(a) + across * sin(a)
		var p := at + r * d
		out.append(VoxelShape.cube(p, size * 1.07, JADE if i % 3 else MINT, 1.02 if live else 0.49, 1.0, 0.77))
		if i % 2 == 0:
			out.append(VoxelShape.cube(p - d * size, size * 0.98, DARK, 0.18))
		if i % 5 == 0:
			var a2 := p + d * size * 1.46 + normal * size * 0.53
			Draw.line(out, p, a2, size * 0.77, MINT, 1.19)
			out.append(VoxelShape.cube(a2, size * 0.79, ORANGE if live else JADE, 1.14))


static func _wick(out: Array, at: Vector3, way: Vector3, h: float, t: float) -> void:
	var side := Vector3.RIGHT if absf(way.y) > 0.8 else UP
	for i in 7:
		var u := i / 6.0
		var bend := sin(t * 9.2 + 5.4 * u) * h * 0.116
		var p := at + way * h * u + side * bend
		var sz := clampf(h * (0.29 - 0.17 * u), 0.043, 0.23)
		out.append(VoxelShape.cube(p, sz, FIRE[clampi(3 - floori(u * 2.91), 1, 3)], 1.57 - u * 0.91))
		if i in [1, 3]:
			out.append(VoxelShape.cube(p + side * sz, sz * 0.71, GOLD, 1.11))


static func _char(out: Array, g: Dictionary, t: float, lit: bool, pillar: bool) -> void:
	var a: Vector3 = g.at + UP * 0.055
	var r := float(g.r)
	for i in 7:
		var way := Vector3.RIGHT.rotated(UP, TAU * i / 7.0)
		var side := way.cross(UP)
		for j in 5:
			var u := (j + 1.0) / 5.0
			var at := a + way * u * r * 0.87 + side * (0.099 if j % 2 else -0.041)
			var sz := 0.18 + u * 0.105
			out.append(VoxelShape.cube(at - UP * (0.48 * sz), sz, CINDER if lit and j % 2 else COAL, 0.1, 1.0, 0.25))
			if lit:
				out.append(VoxelShape.cube(at + side * 0.126 + UP * 0.016, 0.096, RED if j % 2 else GOLD, 0.99))
		if lit:
			_wick(out, a + way * 0.57 * r, UP, 0.39 + sin(i + t * 7.0) * 0.13, t + i)
	if lit and pillar:
		for i in 7:
			var d := Vector3.BACK.rotated(UP, i * TAU / 7.0 + t)
			var col := ORANGE if i % 2 else RED
			Draw.line(out, a + d * 0.29, a + d.rotated(UP, 1.13) * 0.23 + UP * 1.64, 0.151, col, 0.83)
		_wick(out, a + UP * 1.43, UP, 1.02, t)


static func _pit(c: Node, out: Array, g: Dictionary, t: float) -> void:
	var lit: bool = g.hot and c.age >= g.due
	_char(out, g, t, lit, c.spec.form == "raise")
	if g.open or c.drops.any(func(q): return is_same(q.patch, g)):
		rim(out, g.at + UP * 0.11, UP, g.r, t, lit)
		rim(out, g.exit, -UP, 0.71 * float(g.r), -t, lit)
		for j in 7:
			var d := Vector3.FORWARD.rotated(UP, j * TAU / 7.0 - t * 0.32)
			var a: Vector3 = g.exit + d * 0.64
			var span := 0.17 + 0.27 * (1.0 + sin(j * 3.4 + t * 6.2)) * 0.5
			Draw.line(out, a, a - UP * span, 0.092, MINT, 0.92)
	if c.spec.form == "wall":
		for j in 4:
			var side: Vector3 = c.flat_aim().cross(UP)
			var p: Vector3 = g.at + side * (0.21 * j - 0.33) + UP * 0.16
			if lit:
				_wick(out, p, UP, 1.13 + 0.26 * sin(t * 4.2 + j), t + j)
			else:
				out.append(VoxelShape.cube(p, 0.22, JADE, 0.66))


static func _outlet(c: Node, out: Array, g: Dictionary, t: float) -> void:
	rim(out, g.exit, g.dir, g.r, t, g.open)
	if c.spec.form == "wall":
		var a: Vector3 = g.at + UP * 1.07
		var side := (g.dir as Vector3).cross(UP)
		for sign_: int in [-1, 1]:
			var peak := a + side * 0.54 * sign_
			Draw.line(out, a - UP * 0.89, peak, 0.118, JADE, 0.77)
			Draw.line(out, peak, a + UP * 0.89, 0.118, GOLD if g.open else MINT, 0.97)
			if g.open:
				_wick(out, peak, UP, 0.63, t)
	if not g.open:
		var normal: Vector3 = g.dir
		Draw.line(out, g.exit, g.exit + normal * 0.37, 0.104, GOLD, 0.96)
		for i in 4:
			var p: Vector3 = g.exit + UP * (0.47 + i * 0.19)
			out.append(VoxelShape.cube(p, 0.16 - 0.02 * i, ORANGE if i % 2 else GOLD, 0.92))
		return
	var start: Vector3 = g.exit
	var aim: Vector3 = g.at_tip
	var d := start.direction_to(aim)
	var side := d.cross(UP).normalized()
	var n := clampi(ceili(start.distance_to(aim) / 0.114), 4, 36)
	var fan: bool = c.spec.form == "burst"
	for i in n:
		var u := float(i) / n
		var mid := start.lerp(aim, u)
		var r := 0.13 + u * (0.79 if fan else 0.17)
		for j: int in [-1, 0, 1]:
			var p := mid + side * j * r + UP * r * 0.43 * sin(t * 7.4 + j * 1.44 + u * 6.52)
			out.append(VoxelShape.cube(p, 0.153 - u * 0.053, GOLD if j == 0 else ORANGE, 1.17))
			if i % 6 == 0:
				_wick(out, p, UP, 0.31, t + i)


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if calm else float(c.age)
	if c.rear and not c.gates.is_empty():
		var hand: Vector3 = c.ev.caster.tip() if c.held >= 0.0 else c.ev.tip
		rim(out, hand + c.ev.aim_dir * 0.39, c.ev.aim_dir, 0.21, t, false)
	elif not c.rear and not c.jet.is_empty() and not c.gates.is_empty() and c.gates.front().hot:
		var start: Vector3 = c.jet.from
		var end: Vector3 = c.jet.to
		var n := clampi(ceili(start.distance_to(end) / 0.138), 1, 145)
		for i in n:
			var p := start.lerp(end, float(i) / n)
			out.append(VoxelShape.cube(p, 0.14, ORANGE if i % 2 else GOLD, 1.32))
			if i % 5 == 0:
				_wick(out, p, UP, 0.19, t + i)
	for g: Dictionary in c.gates:
		if c.rear:
			_outlet(c, out, g, t)
		else:
			_pit(c, out, g, t)
	if not c.trap.is_empty():
		rim(out, c.trap.at + UP * 0.061, UP, 0.39, t, false)
		for i in 3:
			var d := Vector3.RIGHT.rotated(UP, i * TAU / 3.0)
			Draw.line(out, c.trap.at + UP * 0.05, c.trap.at + d * 0.34 + UP * 0.05, 0.069, RED, 0.83)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var at: Vector3 = c.source.torso.global_position
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 5.0 + t * 1.36)
			var p := at + d * 0.39 - UP * 0.23
			rim(out, p, d, 0.131, t, true)
			_wick(out, p, UP, 0.22, t + i)
	for e: Dictionary in c.embers:
		if is_instance_valid(e.p) and e.p.is_inside_tree():
			var p: Vector3 = e.p.to_global(e.lp)
			var k := clampf((float(e.end) - float(c.age)) * 4.0, 0.0, 1.0)
			_wick(out, p, UP, (0.47 + 0.09 * sin(7.2 * t)) * k, t)
