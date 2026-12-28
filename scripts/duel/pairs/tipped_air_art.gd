extends RefCounted
## Sideways gravity leaves a line of pennants bending into the new
## down. Vertical gravity combs a dark patch with three mint spirals.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const INK := Color("202743")
const WHITE := Color("fffef6")
const MINT := Color("56ffcf")
const SKY := Color("82ddeb")
const IRIS := Color("9354ed")
const PLUM := Color("421a76")
const SEA := Color("12697a")
const CHIPS := [PLUM, IRIS, WHITE, SKY]


static func pay(down: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[MINT, WHITE, SKY] if down else CHIPS, "cold":[INK],
		"size":0.071, "climb_s":0.15, "fill":0.14, "burn_s":0.15, "linger_s":0.24, "emit":0.73, "top":0.73}


static func _feather(out: Array, at: Vector3, way: Vector3, side: Vector3, length: float, w: float, down: bool) -> void:
	var root := at - way * length
	var tip := at - way * w
	var bright := MINT if down else IRIS
	Draw.line(out, root - side * w, tip - side * w, w, SEA if down else PLUM, 0.17)
	Draw.line(out, root, tip, w * 0.73, bright, 0.94)
	Draw.line(out, tip, tip - way * length * 0.38 + side * w * 1.83, w * 0.82, WHITE, 1.21)
	out.append(VoxelShape.cube(at, w, WHITE, 1.16))


static func _sail(out: Array, foot: Vector3, way: Vector3, size: float, t: float, live: bool) -> void:
	var right := way.cross(UP).normalized()
	var bend := way + right * 0.78
	var top := foot + (UP * 1.71 + bend * (0.41 if live else 0.24)) * size
	Draw.line(out, foot, top, size * 0.109, PLUM, 0.29)
	Draw.line(out, foot + right * 0.084, top + right * 0.084, size * 0.067, IRIS, 0.77)
	for i in 4:
		var wide := (0.81 - i * 0.149) * size
		var p := top - (UP + bend * 0.21) * (0.13 * i * size)
		var end := p + bend * wide + UP * (0.11 * sin(t * 6.0 + i * 0.77) + 0.07)
		Draw.line(out, p, end, 0.131 * size, WHITE if i == 0 else IRIS.lerp(PLUM, i * 0.23), 0.83 if live else 0.39)
		out.append(VoxelShape.cube(end, 0.096 * size, WHITE, 1.1))
	_feather(out, foot + UP * 0.18 + way * (size * 0.74), way, right, 1.25 * size, 0.096, false)


static func _front(c: Node, out: Array, t: float) -> void:
	for g: Dictionary in c.wind.gusts:
		var lead: float = c.wind.head(g)
		var trail: float = c.wind.tail(g)
		var n := 17 if g.ring else (9 if g.half > 0.11 else 4)
		for i in n:
			var u := (i + 0.5) / n
			var d := (g.dir as Vector3).rotated(UP, (u * 2.0 - 1.0) * float(g.half))
			var side := d.cross(UP).normalized()
			var offset := 0.097 * (i % 5 - 2) + 0.061 * sin(t * 4.0 + i)
			var tip: Vector3 = g.from + d * lerpf(lead, trail, (i % 4) * 0.084) + UP * offset
			_feather(out, tip, d, side, minf(lead - trail, 0.65 + 0.25 * (i % 3)), 0.072, false)
	for q: Dictionary in c.gates:
		if q.kind == "wall":
			_sail(out, q.at, c.flat_aim(), 1.0, t + (q.at as Vector3).z, c.age >= q.due)
		else:
			for i in 5:
				var way: Vector3 = c.flat_aim().rotated(UP, TAU * i / 5.0)
				_sail(out, q.at + way * float(q.r) * 0.7, way, 0.46, t + i, c.age >= q.due)
	for s: Dictionary in c.falling.values():
		if not is_instance_valid(s.f) or not is_instance_valid(s.f.torso):
			continue
		var body: Vector3 = s.f.torso.global_position
		var way: Vector3 = s.way
		for i in 5:
			var pos := body + UP * (i * 0.16 - 0.32) + way.cross(UP) * (0.31 if i % 2 else -0.31)
			_feather(out, pos + way * (0.61 + 0.14 * sin(i + t * 7.0)), way, UP, 0.51, 0.069, false)
	for r: Dictionary in c.loose.values():
		_feather(out, r.p.pos + UP * 0.06, r.way, UP, 0.33, 0.056, false)


static func _drop(c: Node, out: Array, q: Dictionary, t: float) -> void:
	var at: Vector3 = q.at + UP * 0.071
	var r := float(q.r)
	var top := float(c.cfg.height_m)
	var progress := clampf((float(c.age) - float(q.born)) / (float(q.due) - float(q.born)), 0.0, 1.0)
	var age := maxf(0.0, float(c.age) - float(q.due))
	var width := clampf(r * 0.12, 0.123, 0.19)
	for j in 3:
		for i in 12:
			var u := (i + 1.0) / 12.0
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 3.0 + u * 1.68 - t * 1.34)
			var a := at + d * r * u
			out.append(VoxelShape.cube(a - UP * 0.071, width * 1.71, INK, 0.04))
			out.append(VoxelShape.cube(a + UP * 0.061, width * 0.69, WHITE if i == 11 else MINT, 0.55 + 0.63 * progress))
			if i % 3 == 2:
				var dot := at + d.rotated(UP, 0.72) * r
				out.append(VoxelShape.cube(dot + UP * 0.03, width * 0.84, SKY, 0.87))
	if not q.open:
		for i in 3:
			var d := Vector3.BACK.rotated(UP, i * TAU / 3.0)
			var h := top - 0.77 - progress * 1.24
			_feather(out, at + UP * h + d * (r * 0.43), -UP, d, 0.59, 0.092, true)
		return
	for i in 7:
		var d := Vector3.BACK.rotated(UP, i * TAU / 7.0)
		var y := 0.18 + (top - 1.06) * fposmod(i * 0.61 - t * 2.6, 1.0)
		_feather(out, at + d * r * 0.77 + UP * y, -UP, d, 0.79, 0.081, true)
	if age < 0.31:
		var rush := sqrt(age / 0.31)
		for i in 16:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 16.0)
			var base := at + d * rush * r * 1.17 + UP * (0.064 + 0.078 * (i % 2))
			Draw.line(out, base - d * 0.31, base, 0.131 - 0.061 * rush, WHITE if i % 2 else SKY, 0.8)


static func paint(c: Node, out: Array) -> void:
	var quiet := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if quiet else float(c.age)
	var col := MINT if c.down else IRIS
	if c.down:
		for q: Dictionary in c.gates:
			_drop(c, out, q, t)
	else:
		_front(c, out, t)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 1.52), 1, 12)
		for i in n:
			var tip := a.lerp(b, (i + 1.0) / n)
			_feather(out, tip, a.direction_to(b), UP, minf(1.47, a.distance_to(b) / n), 0.068, c.down)
	if not c.trap.is_empty():
		for i in 8:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 8.0)
			var r := float(c.trap.r)
			var a: Vector3 = c.trap.at + UP * 0.069 + d * (r * 0.87)
			_feather(out, a, -d if c.down else d, d.cross(UP), 0.41, 0.081, c.down)
		out.append(VoxelShape.cube(c.trap.at + UP * 0.15, 0.21, col, 1.16 if c.age >= c.trap.arm else 0.27))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 7.0 + t * 1.35)
			var at: Vector3 = c.source.torso.global_position + d * 0.41 + UP * (0.09 * (i % 3) - 0.21)
			_feather(out, at, -UP if c.down else d, d.cross(UP), 0.29, 0.052, c.down)
	for q: Dictionary in c.impacts:
		for i in 9:
			var d := Vector3.BACK.rotated(UP, i * TAU / 9.0)
			var gap := 0.16 + (float(c.age) - float(q.born)) * 1.87
			var tip: Vector3 = q.at + d * gap + UP * (0.16 * (i % 3 - 1))
			out.append(VoxelShape.cube(tip, 0.14 - 0.092 * gap, WHITE if i % 2 else col, 1.23))
