extends RefCounted
## Three translucent-looking cups orbit the solid one. The mouths he may fall out of are the shared passage's
## (scripts/duel/passage.gd); here are the shell in flight, the standing doorways of the zone forms, torn like the floor,
## and a pearl that drops from each mouth towards its shadow.
const Routes := preload("res://scripts/duel/pairs/shell_routes.gd")
const UP := Vector3.UP
const SEAM := Color("3cffe7")
const LILAC := Color("ba82ff")
const PEARL := Color("feffea")
const VOID := Color("0c122a")
const DUSK := Color("453269")
const STONE := [Color("8d8676"), Color("6d675c"), Color("aaa28e")]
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


## A doorway torn in nothing: nine uneven slabs of floor on edge, lit only along their seams. The real one is dark inside.
static func _door(out: Array, p: Vector3, x: Vector3, y: Vector3, r: float, real: bool, clock: float) -> void:
	var normal := x.cross(y).normalized()
	for i in 36:
		var a := TAU * i / 36.0
		var s := i / 4
		var edge := x * cos(a) + y * sin(a)
		var far := r * (0.94 + 0.14 * absf(sin(s * 2.3 + 0.7)))
		var lean := normal * r * 0.10 * sin(s * 4.1)
		var seam := i % 4 == 0
		out.append(VoxelShape.cube(p + edge * far + lean, r * 0.17, SEAM if seam else STONE[s % 3], 0.6 if seam else 0.0))
		out.append(VoxelShape.cube(p + edge * (far + r * 0.16) + lean, r * 0.18, STONE[(s + i) % 3], 0.0))
		if (i + s) % 3 == 0:
			out.append(VoxelShape.cube(p + edge * (far + r * 0.32) + lean, r * 0.15, STONE[(s + 1) % 3], 0.0))
		if i % 2:
			out.append(VoxelShape.cube(p + edge * (far - r * 0.13) + lean - normal * r * 0.07, r * 0.09, LILAC if i % 4 == 1 else SEAM, 0.45))
	if real:
		for i in range(-3, 4):
			for j in range(-3, 4):
				if i * i + j * j <= 13:
					out.append(VoxelShape.cube(p + (x * i + y * j) * r * 0.21 - normal * r * 0.06, r * 0.23, VOID, 0.0))
	for i in 6:
		var u := fposmod(clock * 0.9 + i / 6.0, 1.0)
		var v := x * cos(i * 2.4) + y * sin(i * 2.4)
		out.append(VoxelShape.cube(p + v * r * (1.0 - u) * 0.9, r * 0.08 * (1.0 - 0.5 * u), PEARL, 0.8))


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
	for i in 4:
		if (i != g.index and c.exposed) or g.passed:
			continue
		var at := Routes.mouth(g, i)
		for j in 19:
			var u := fposmod(t * 1.31 + j / 19.0, 1.0)
			var pearl := at - UP * (u * 1.78)
			var offset := side.rotated(UP, u * TAU * 1.35 + j % 2 * PI) * r * (0.91 - 0.66 * u)
			out.append(VoxelShape.cube(pearl + offset, 0.101 * k, PEARL if j % 4 == 0 else SEAM, 0.67))
