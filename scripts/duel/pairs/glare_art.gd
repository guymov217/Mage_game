extends RefCounted
const UP := Vector3.UP
const WHITE := Color("fffde7")
const SUN := Color("ffd275")
const COAL := Color("a83326")
const SKY := Color("96f4ff")
const STREAM := Color("369def")
const TEAL := Color("67dcca")
const GOLD := Color("eda546")
const SPECTRUM := [Color("fc716b"), Color("ffc76c"), Color("f7ef97"), Color("6ee0ad"), Color("66dff1"), Color("779dec"), Color("c195ee")]


static func palette(s: String) -> Array:
	match s:
		"fire": return [COAL, GOLD, SUN, WHITE]
		"water": return [STREAM, TEAL, SKY, WHITE]
	return [GOLD, SUN, SKY, WHITE]


static func mark(s: String) -> Dictionary:
	return {"kind":"plaster", "colors":palette(s), "cold":[GOLD,WHITE], "size":0.048, "fill":0.11,
		"emit":0.82, "climb_s":0.146, "burn_s":0.17, "linger_s":0.39, "top":0.82}


static func star(out: Array, at: Vector3, size: float, hue: Color) -> void:
	if size < 0.03:
		return
	out.append(VoxelShape.cube(at, 0.134 * size, WHITE, 1.16))
	for d: Vector3 in [UP, -UP, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		out.append(VoxelShape.cube(at + d * (0.111 * size), 0.077 * size, hue, 1.24))
		out.append(VoxelShape.cube(at + d * (0.19 * size), 0.048 * size, WHITE, 1.13))


static func flare(t: float, _speed: float) -> Array:
	var out := []
	for i in 8:
		var d := UP.rotated(Vector3.BACK, i * TAU / 8.0 + t * 5.3)
		for j in 5:
			var p := d * (0.167 + 0.062 * sin(j * 0.84)) + Vector3.BACK * (j * 0.154 - 0.14)
			out.append(VoxelShape.cube(p, 0.181 - j * 0.019, GOLD if j <= 2 else COAL, 0.96))
	star(out, Vector3.FORWARD * 0.26, 1.91, SUN)
	return out


static func jet(t: float, _speed: float) -> Array:
	var out := []
	for j in 3:
		for i in 12:
			var d := UP.rotated(Vector3.BACK, j * TAU / 3.0 + t * 5.6 + i * 0.39)
			var a := d * (0.086 + i * 0.011) + Vector3.BACK * (0.094 * i - 0.21)
			out.append(VoxelShape.cube(a, 0.157 - i * 0.008, SKY if j == 0 else STREAM, 0.69))
	star(out, Vector3.FORWARD * 0.24, 1.17, WHITE)
	return out


static func _flame(out: Array, root: Vector3, d: Vector3, t: float, size: float, k: float) -> void:
	for j in 6:
		var u := j / 6.0
		var p := root + (UP * (j * 0.129 + 0.035 * sin(t * 5.1 + j)) + d * u * (0.105 * sin(j * 0.74 + t * 4.9))) * size
		out.append(VoxelShape.cube(p, size * (0.206 - j * 0.023), WHITE if j < 4 else SUN, 1.39 * k))
		out.append(VoxelShape.cube(p - d * size * 0.119, size * (0.147 - j * 0.015), GOLD if j < 3 else SUN, 0.91 * k))


static func crown(out: Array, at: Vector3, t: float, k: float, hot: bool) -> void:
	star(out, at + UP * 1.09, 1.27 * k, SUN)
	if hot:
		for i in 7:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 7.0)
			_flame(out, at + d * 0.357 - UP * (0.56 - 0.21 * cos(i * 1.72)), d, t + i, 0.72 + 0.43 * k, k)
			var u := fposmod(t * 0.7 + i * 0.43, 1.0)
			out.append(VoxelShape.cube(at + d * (0.45 - u * 0.23) + UP * u, 0.077 * k, WHITE, k * 1.47))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var turn := t * (0.34 if calm else 1.0)
	var colors := palette(c.spec.subject)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for q: Dictionary in c.waves:
		var u := clampf((t - float(q.born)) / 0.37, 0.0, 1.0)
		star(out, q.at, (1.0 - u) * (1.73 if calm else 2.89), SUN)
		for i in 12:
			var p := (side * cos(i * PI / 6.0) + UP * sin(i * PI / 6.0)).normalized()
			for j in 3:
				out.append(VoxelShape.cube(q.at + p * (0.26 * j + u * 0.96), (1.0 - u) * 0.135, colors[(i + j) % 4], 0.73))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.13), 8, 139)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			var u := i * 0.42 + turn * 5.12
			out.append(VoxelShape.cube(p, 0.134, WHITE, 0.86))
			out.append(VoxelShape.cube(p + (UP * sin(u) + side * cos(u)) * 0.121, 0.103, colors[i % 3], 0.92))
	for e: Dictionary in c.screens:
		var h := smoothstep(0.0, float(c.cfg.arm_s), t - float(e.born)) * smoothstep(0.0, 0.37, float(e.end) - t)
		var tall: bool = e.kind == "raise"
		for i in 11:
			var axis := d.rotated(UP, i * TAU / 11.0 + turn * 0.62)
			var p: Vector3 = e.a.lerp(e.b, i * 0.1) - UP * 0.68
			if tall:
				p += axis * 0.397
			if c.spec.subject == "fire":
				_flame(out, p, axis, turn + i, h * (3.63 if tall else 2.31), 0.83)
			else:
				var drop := fposmod(i * 0.13 + turn * 0.86, 1.0)
				var b := p + UP * h * drop * (3.5 if tall else 2.1)
				star(out, b, h * 0.77, colors[i % 4])
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at
		for i in 6:
			var ray := d.rotated(UP, TAU * i / 6.0)
			for j in 5:
				var p := at + UP * 0.074 + ray * (0.183 + j * 0.137) + ray.cross(UP) * (0.21 * sin(j * 0.86))
				out.append(VoxelShape.cube(p, 0.15 - j * 0.014, colors[j % 4], 0.59))
		star(out, at + UP * 0.17, 1.07, colors[1])
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 7:
			var ray := d.rotated(UP, turn * 1.27 + i * TAU / 7.0)
			star(out, c.source.torso.global_position + ray * 0.53 + UP * (0.27 * sin(turn * 2.0 + i)), 0.63, colors[i % 4])
