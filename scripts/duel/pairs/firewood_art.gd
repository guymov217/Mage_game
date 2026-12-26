extends RefCounted
## The bench folds its feet, tumbles like a kicked chair, then comes
## apart into pins. The surviving end of each pin smokes independently.
const UP := Vector3.UP
const WOOD := [Color("462837"), Color("965443"), Color("e29e55"), Color("f6c178")]
const EMBER := Color("ff6b21")
const FLAME := [Color("b51c22"), EMBER, Color("ffce44"), Color("fff3b8")]
const ASH := Color("372e40")
const IRON := Color("6f7b8d")
const SPARK := Color("fff0bb")


static func _log(out: Array, a: Vector3, b: Vector3, size: float, col: Color, e := 0.0) -> void:
	var n := clampi(ceili(a.distance_to(b) / size), 1, 36)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), size, col, e))


static func _fire(out: Array, spot: Vector3, t: float, seed: int, scale: float) -> void:
	var u := 9.4 * t + seed * 4.22
	var side := Vector3(cos(u), 0, sin(u))
	for j in 4:
		var p := spot + (UP * j * (0.064 + sin(u) * 0.017) + side * j * 0.014) * scale
		out.append(VoxelShape.cube(p, scale * (0.112 - j * 0.022), FLAME[3 - j], 1.2 - j * 0.18))
	var r := fposmod(t * 1.73 + seed * 0.287, 1.0)
	out.append(VoxelShape.cube(spot + (UP * (0.24 + r * 0.34) + side * 0.09) * scale, (0.064 - 0.042 * r) * scale, ASH, 0.04))


static func _stool(out: Array, at: Vector3, turn: Basis, t: float, s: float, hot: bool, metal: bool) -> void:
	var x := turn.x * s
	var y := turn.y * s
	var z := turn.z * s
	var timber: Color = IRON if metal else WOOD[1]
	for i: int in [-1, 0, 1]:
		var seat := at + z * i * 0.115
		_log(out, seat - x * 0.37, seat + x * 0.37, 0.124 * s, timber if i != 0 else WOOD[0])
		if hot:
			_fire(out, seat + x * sin(i * 3.8) * 0.21, t, 5 + i, 1.2 * s)
	for side: int in [-1, 1]:
		var shoulder := at + x * (side * 0.28)
		for row: int in [-1, 1]:
			var knee := shoulder + z * (row * 0.126)
			var kick := sin(t * 12.0 + row) * side * 0.13
			_log(out, knee, knee - y * 0.4 + z * kick + x * side * 0.08, 0.094 * s, timber)
			out.append(VoxelShape.cube(knee + y * 0.06, s * 0.069, SPARK, 0.51, 1.0, 0.78))
		_log(out, shoulder + z * 0.12, shoulder + y * 0.49 + z * 0.18, 0.091 * s, timber)
	for j: float in [0.26, 0.43]:
		var back := at + y * j + z * 0.16
		_log(out, back - x * 0.31, back + x * 0.31, 0.088 * s, IRON if metal else WOOD[2])
		if hot:
			_fire(out, back - x * 0.19, t, 7, s)
			_fire(out, back + x * 0.24, t, 3, s)


static func flying(t: float, speed: float, c: Node) -> Array:
	var out := []
	var tumble := Basis(Vector3.RIGHT, -t * 8.0) * Basis(UP, t * 3.3)
	_stool(out, Vector3.ZERO, tumble, t, 0.74, not c.doused, c.iron())
	for i in 20:
		var u := fposmod(t * 3.8 + i * 0.057, 1.0)
		var p := Vector3(cos(i) * 0.2, sin(i) * 0.21 + u * 0.17, 0.31 + u * minf(speed * t, 1.06))
		out.append(VoxelShape.cube(p, 0.069 * (1.0 - u), ASH if c.doused else FLAME[i % 3], 0.93))
	return out


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	var frame := Basis.looking_at(d, UP)
	if t < float(c.cfg.wind_s) and is_instance_valid(c.source):
		var to: Vector3 = c.ev.tip
		var u := t / float(c.cfg.wind_s)
		var at := (c.prop.at as Vector3).lerp(to, u) + UP * (sin(u * PI) * 0.78)
		_stool(out, at, frame.rotated(side, u * TAU), t, 0.74, not c.doused, c.iron())
	if not c.thread.is_empty() and not c.thrown.is_empty():
		var p: SolidPieces.Piece = c.thrown[0]
		_log(out, c.thread.from, p.pos, 0.069, EMBER, 0.81)
	if not c.trap.is_empty() or c.base.is_finite():
		var post: bool = c.base.is_finite()
		var at: Vector3 = c.base if post else c.trap.at
		_stool(out, at + UP * (0.52 if post else 0.26), frame.rotated(side, 0.11 * sin(t * 7.0)), t, 1.12 if post else 0.66, not c.doused, c.iron())
		for k in 6:
			var a := at + UP * 0.044 + side * sin(k * 4.2) * 0.38
			_log(out, a, a + d.rotated(UP, k * 2.4) * 0.63, 0.071, WOOD[0])
			if not c.doused:
				_fire(out, a, t, k, 0.6)
	if is_instance_valid(c.gate):
		var spot: Vector3 = c.gate.global_position
		for i in range(-7, 8):
			var a := spot + side * i * 0.211
			var b := a + UP * (0.99 + sin(i * 7.64) * 0.124) + d * sin(i * 2.8) * 0.073
			_log(out, a, b, 0.172, WOOD[(i + 7) % 3])
			if not c.doused:
				_fire(out, b, t, i, 1.0)
		for i: int in [-1, 1]:
			var bar := spot + UP * 0.56 + d * i * 0.153
			_log(out, bar - side * 1.57 - UP * 0.31, bar + side * 1.57 + UP * 0.28, 0.121, WOOD[2])
	if c.coat > 0.0 and is_instance_valid(c.source):
		for j in 5:
			var at: Vector3 = c.source.torso.global_position + (side * 0.41).rotated(UP, t * 2.2 + j * TAU / 5.0)
			_log(out, at - UP * 0.18, at + UP * 0.17, 0.068, WOOD[2])
			if not c.doused:
				_fire(out, at + UP * 0.18, t, j, 0.71)
	for b: Dictionary in c.burns:
		for i in b.chips.size():
			var chip: RefCounted = b.chips[i]
			if not chip.holds():
				continue
			var point: Vector3 = chip.at()
			var tip: Vector3 = point + chip.out() * (0.106 + (i % 4) * 0.029)
			if b.brand:
				var turn: Transform3D = chip.frame()
				for j: int in [-1, 0, 1]:
					var end := tip + turn.basis.x * j * 0.064
					_log(out, end - turn.basis.z * 0.088, end + turn.basis.z * 0.088, 0.053, EMBER, 0.9)
			else:
				_log(out, point, tip, 0.037, WOOD[i % 3])
			_fire(out, tip, t, i, 0.55 if not b.brand else 0.89)
