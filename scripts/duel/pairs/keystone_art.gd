extends RefCounted
## Cut limestone and a brass cramp over a cobalt bevel. The wedge
## narrows at its heel. Its old mortar falls vertically as it lifts.
const UP := Vector3.UP
const LAPIS := Color("253954")
const DUST := Color("e3ceb1")
const GOLD := Color("ffcb6f")
const STONE := [Color("465169"), Color("827e88"), Color("bab1a7"), DUST]


static func _edge(out: Array, from: Vector3, to: Vector3, size: float, col: Color, emit := 0.0) -> void:
	var n := clampi(ceili(from.distance_to(to) / size), 1, 45)
	for i in n:
		out.append(VoxelShape.cube(from.lerp(to, (i + 0.5) / n), size, col, emit, 0.86))


static func _block(out: Array, at: Vector3, frame: Basis, scale: float, t: float) -> void:
	var x := frame.x * scale
	var y := frame.y * scale
	var z := -frame.z * scale
	for j in range(-2, 3):
		var r := 1 if j == -2 else (2 if j <= 0 else 3)
		for i in range(-r, r + 1):
			var point := at + x * i * 0.111 + y * j * 0.113
			for k in range(-1, 2):
				var ink: Color = STONE[2 if j == 2 else (i * 3 + j + k + 17) % 3]
				if i == 0 and j < 2:
					ink = LAPIS
				out.append(VoxelShape.cube(point + z * k * 0.109, 0.116, ink, 0.0, 0.91))
	var ridge := at + y * 0.302
	_edge(out, ridge - x * 0.33, ridge + x * 0.33, 0.087 * scale, DUST)
	for face: float in [-1.0, 1.0]:
		var seal := at + z * face * 0.194
		var e := 0.69 + 0.18 * sin(10.0 * t)
		_edge(out, seal - y * 0.22, seal + y * 0.12, 0.077 * scale, GOLD, e)
		for side: float in [-1.0, 1.0]:
			_edge(out, seal + y * 0.12, seal + x * side * 0.21, 0.067 * scale, GOLD, e)
			out.append(VoxelShape.cube(seal + y * 0.16 + x * side * 0.29, 0.076 * scale, LAPIS, 0.09))


static func flying(t: float, speed: float) -> Array:
	var out := []
	_block(out, Vector3.ZERO, Basis(Vector3.BACK, t * 2.8) * Basis(Vector3.RIGHT, sin(5.5 * t) * 0.26), 0.91, t)
	for i in 18:
		var u := fposmod(i * 0.379 + t * 2.3, 1.0)
		var track := Vector3(0.29 * cos(i), 0.21 * sin(i) - u * u * 0.19, minf(t * speed, 1.17) * u + 0.17)
		out.append(VoxelShape.cube(track, 0.095 * (1.0 - u), STONE[i % 4], 0.0))
	return out


static func _fracture(out: Array, at: Vector3, d: Vector3, t: float) -> void:
	var side := d.cross(UP)
	for i in 7:
		var dir := d.rotated(UP, i * 2.4)
		var last := at
		for j in 4:
			var p := at + dir * (j + 1) * 0.21 + side * sin(i + j * 1.93) * 0.12
			_edge(out, last, p, 0.082, LAPIS)
			_edge(out, last + UP * 0.035, p + UP * 0.035, 0.042, GOLD, 0.58 + sin(i + t * 7.8) * 0.31)
			last = p


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP)
	var frame := Basis.looking_at(forward, UP)
	if t < 0.77:
		for i in 26:
			var u := clampf(t * (1.0 + 0.4 * cos(i)), 0.0, 1.0)
			var p: Vector3 = c.prop.at + side * sin(i * 2.1) * 0.55 - UP * (u * u * 3.4)
			out.append(VoxelShape.cube(p + forward * sin(1.7 * i + u) * 0.3, 0.127 * (1.0 - u), DUST, 0.0))
	if t < float(c.cfg.wind_s):
		var u := t / float(c.cfg.wind_s)
		var from: Vector3 = c.prop.at
		_block(out, from.lerp(c.ev.tip, u) + UP * sin(u * PI) * 0.84, frame.rotated(side, u * TAU), 1.0, t)
	if not c.thread.is_empty() and not c.thrown.is_empty():
		var p: SolidPieces.Piece = c.thrown[0]
		for n in range(1, 11):
			var pos: Vector3 = (c.thread.from as Vector3).lerp(p.pos, 0.09 * n)
			out.append(VoxelShape.cube(pos + side * sin(t * 16.0 + n) * 0.079, 0.092, GOLD, 0.71))
	if is_instance_valid(c.gate):
		var foot: Vector3 = c.gate.global_position
		for i in range(-5, 6):
			for j in 4:
				var at := foot + side * (i * 0.294 + (j % 2) * 0.052) + UP * (0.141 + j * 0.263)
				if j < 3 or absi(i) > 1:
					out.append(VoxelShape.cube(at, 0.285, STONE[(i + j + 6) % 3], 0.0))
					if j == 3:
						out.append(VoxelShape.cube(at + UP * 0.135, 0.177, DUST, 0.0))
		_block(out, foot + UP * 0.938, frame, 1.09, t)
	if c.base.is_finite():
		var at: Vector3 = c.base
		var lift := fposmod(t * 3.6, PI)
		_fracture(out, at + UP * 0.044, forward, t)
		for k in 3:
			var radius := 0.49 - k * 0.1
			_edge(out, at + UP * (0.12 + k * 0.18) - side * radius, at + UP * (0.12 + k * 0.18) + side * radius, 0.202, STONE[k])
		_block(out, at + UP * (0.94 + 0.15 * sin(lift)), frame.rotated(UP, sin(t * 4.5) * 0.26), 0.96, t)
	if not c.trap.is_empty():
		var spot: Vector3 = c.trap.at
		_fracture(out, spot + UP * 0.044, forward, t)
		_block(out, spot + UP * 0.14, frame.rotated(side, PI * 0.49), 0.85, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 3:
			var d := forward.rotated(UP, t * 2.1 + i * TAU / 3.0)
			var at: Vector3 = c.source.torso.global_position + d * 0.46
			_block(out, at, Basis.looking_at(d, UP), 0.39, t)
	for split: Dictionary in c.cracks:
		var u := (t - float(split.t)) / 0.27
		for i in 16:
			var d := (forward.rotated(UP, i * 2.4) + UP * absf(sin(i * 5.2))).normalized()
			var at: Vector3 = split.at + d * 0.93 * u
			out.append(VoxelShape.cube(at, (1.0 - u) * 0.119, STONE[i % 3], 0.0))
