extends RefCounted
## Three translucent-looking cups orbit the solid one. Each doorway
## unfolds into four stepped horns and a pearl drops towards its shadow.
const Routes := preload("res://scripts/duel/pairs/shell_routes.gd")
const UP := Vector3.UP
const SEAM := Color("3cffe7")
const LILAC := Color("ba82ff")
const PEARL := Color("feffea")
const VOID := Color("0c122a")
const DUSK := Color("453269")
const MIX := [LILAC, DUSK, SEAM, PEARL]


static func shimmer() -> Dictionary:
	return {"kind": "plaster", "colors": MIX, "emit": 0.28, "size": 0.04, "fill": 0.14,
		"climb_s": 0.11, "burn_s": 0.14, "linger_s": 0.39, "top": 0.9, "run_m": 0.29}


static func _cup(out: Array, p: Vector3, d: Vector3, t: float, k: float) -> void:
	var edge := d.cross(UP).normalized() if absf(d.y) < 0.9 else Vector3.RIGHT
	for i in 16:
		var q := edge.rotated(d, TAU * i / 16.0 + t * 2.5)
		out.append(VoxelShape.cube(p + q * k * 0.156, k * 0.078, SEAM if i % 4 else PEARL, 0.72))
		out.append(VoxelShape.cube(p + (q * 0.112 - d * 0.061) * k, k * 0.064, LILAC, 0.45))
		if i % 4 == 0:
			for j in range(1, 5):
				out.append(VoxelShape.cube(p + (q * (0.12 - j * 0.022) - d * (0.061 + j * 0.05)) * k, k * 0.067, DUSK if j < 4 else SEAM, 0.22))
	out.append(VoxelShape.cube(p + d * 0.093 * k, k * 0.115, PEARL, 0.96))


static func flight(t: float, _speed: float) -> Array:
	var out := []
	_cup(out, Vector3.ZERO, Vector3.FORWARD, t, 1.0)
	return out


static func _door(out: Array, p: Vector3, x: Vector3, y: Vector3, r: float, real: bool, clock: float) -> void:
	var normal := x.cross(y).normalized()
	for i in 32:
		var a := TAU * i / 32.0
		var edge := x * cos(a) + y * sin(a)
		var n := i % 8
		var lip := p + edge * r * (1.0 + 0.12 * cos(a * 4.0))
		out.append(VoxelShape.cube(lip, r * 0.249, SEAM if n < 5 else LILAC, 0.52))
		out.append(VoxelShape.cube(lip - edge * r * 0.18, r * 0.19, DUSK if n else PEARL, 0.22))
		if n in [0, 1, 7]:
			for j in (3 if n == 0 else 1):
				var crest := lip + edge * r * (0.18 + 0.15 * j) + normal * r * j * 0.096
				out.append(VoxelShape.cube(crest, r * (0.23 - 0.032 * j), PEARL if j == 2 else LILAC, 0.57))
	if real:
		for i in range(-3, 4):
			for j in range(-3, 4):
				if i * i + j * j <= 13:
					out.append(VoxelShape.cube(p + (x * i + y * j) * r * 0.21, r * 0.23, VOID, 0.0))
	for i in 8:
		var a := TAU * i / 8.0 + clock * 3.1
		var v := x * cos(a) + y * sin(a)
		out.append(VoxelShape.cube(p + (v * 0.78 + normal * 0.13) * r, r * 0.13, PEARL, 0.96))


static func centre(c: Node, p: Vector3) -> Vector3:
	return p + UP * (1.64 if c.spec.form == "raise" else 1.08 if c.spec.form == "wall" else 0.093)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var n := 1 if c.exposed else 4
	var side: Vector3 = c.flat_aim().cross(UP)
	for p: SolidPieces.Piece in c.thrown:
		if c.exposed or not p.in_flight():
			continue
		var d := p.vel.normalized()
		var arm := d.cross(UP).normalized() if absf(d.y) < 0.9 else Vector3.RIGHT
		for i in 3:
			var offset := arm.rotated(d, TAU * i / 3.0 + t * 4.0) * minf(t * 5.0, 0.55)
			_cup(out, p.pos + offset - d * 0.17, d, t, 0.93)
	if not c.drift.is_empty() and not c.exposed:
		var dt := t - float(c.drift.born)
		var d: Vector3 = c.drift.dir
		var centreline: Vector3 = c.drift.at + d * dt * float(c.by_size("speed_mps"))
		for i in 3:
			var offset := side.rotated(d, TAU * i / 3.0 + t * 4.0) * 0.55
			_cup(out, centreline + offset, d, t, maxf(0.04, 0.93 - dt * 5.0))
	if not c.jet.is_empty():
		var length := clampi(ceili(c.jet.from.distance_to(c.jet.to) / 0.122), 3, 115)
		for i in n:
			for j in length:
				var u := float(j) / (length - 1)
				var lane: Vector3 = c.jet.from.lerp(c.jet.to, u)
				if i > 0:
					lane += side.rotated(c.jet.dir, TAU * (i - 1) / 3.0 + t * 2.0) * (0.45 * sin(PI * u))
				out.append(VoxelShape.cube(lane, 0.104, PEARL if j % 9 == 0 else LILAC if i else SEAM, 0.52))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in n:
			var d := side.rotated(UP, i * TAU / 4.0 + t * 1.7)
			_cup(out, c.source.torso.global_position + d * 0.64, d, t, 0.84)
	for i in mini(n, c.field.size()):
		var p := centre(c, c.field[i])
		var high: bool = c.spec.form in ["wall", "raise"]
		var y := UP * (1.41 if c.spec.form == "wall" else 1.78) if high else side.cross(UP)
		_door(out, p, side, y, 0.50, i == 0, t)
		for j in 8:
			var pos: Vector3 = c.field[i] + UP * (0.14 + j * (0.16 if high else 0.045))
			var shift := side.rotated(UP, t * 2.0 + j * 0.28) * (0.31 if high else 0.42 - j * 0.052)
			out.append(VoxelShape.cube(pos + shift, 0.083, SEAM if j % 3 else LILAC, 0.36))
	if c.gate.is_empty():
		return
	var g: Dictionary = c.gate
	var k := 1.0 - clampf((t - float(g.born)) / float(c.cfg.fade_s), 0.0, 0.99) if g.passed else 1.0
	var r := float(c.cfg.ring_m) * k
	_door(out, g.base + UP * 0.11, side, side.cross(UP), r, true, t)
	for i in 4:
		if i != g.index and c.exposed:
			continue
		var at := Routes.mouth(g, i)
		_door(out, at, side, side.cross(UP), r, i == g.index, t)
		for j in 19:
			var u := fposmod(t * 1.31 + j / 19.0, 1.0)
			var pearl := at - UP * (u * 1.78)
			var offset := side.rotated(UP, u * TAU * 1.35 + j % 2 * PI) * r * (0.91 - 0.66 * u)
			out.append(VoxelShape.cube(pearl + offset, 0.101 * k, PEARL if j % 4 == 0 else SEAM, 0.67))
