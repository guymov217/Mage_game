extends RefCounted
## Riveted steel, a cutaway blue core and the brass gills of a running fish.
## Each hanging drop actually starts at the struck cell. No detached halo.
const UP := Vector3.UP
const STEEL := Color("9fb3c8")
const SHADE := Color("455677")
const SILVER := Color("e7f6ff")
const DARK := Color("102f52")
const BLUE := Color("086cd8")
const AQUA := Color("56ebff")
const FLASH := Color("ffe26a")
const BRASS := Color("c78d46")


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[STEEL, SHADE, AQUA], "cold":[SILVER, BLUE], "emit":0.42, "size":0.055,
		"fill":0.15, "climb_s":0.08, "burn_s":0.31, "linger_s":0.76, "top":0.86}


static func _shell(out: Array, at: Vector3, d: Vector3, s: float, t: float, fins: bool, iced := false) -> void:
	var side := d.cross(UP).normalized() if absf(d.y) < 0.99 else Vector3.RIGHT
	var up := side.cross(d).normalized()
	var water := SILVER if iced else AQUA
	for j in 8:
		var u := j / 7.0
		var r := s * (0.31 if j < 6 else 0.24)
		var p := at + d * s * (u - 0.45)
		out.append(VoxelShape.cube(p, r * 1.18, water if j != 6 else BLUE, 0.84))
		for i in 8:
			if j in [2, 3, 4] and i % 2 == 0:
				continue
			var a := i * TAU / 8.0
			var n := side * cos(a) + up * sin(a)
			var c := STEEL if i < 4 else SHADE
			if j == 1 or j == 5:
				c = BRASS if fins else SILVER
			out.append(VoxelShape.cube(p + n * r, 0.215 * s, c, 0.21, 1.0, 0.96))
	if not fins:
		return
	for sign_ in [-1.0, 1.0]:
		for j in 8:
			var u := j / 7.0
			var fin := at + s * (side * float(sign_) * (0.14 + u * 0.78) - d * (u * 0.42) + up * sin(9.6 * t + u * 2.8) * 0.24)
			out.append(VoxelShape.cube(fin, 0.147 * s, BRASS if j == 7 else water, 0.48))
			var tail := at + s * (side * sin(10.0 * t + u * 1.65) * 0.36 - d * (0.39 + 0.56 * u) + up * float(sign_) * u * u * 0.42)
			out.append(VoxelShape.cube(tail, 0.17 * s, water if j == 7 else STEEL, 0.42))
		out.append(VoxelShape.cube(at + s * (d * 0.35 + side * 0.31 * float(sign_) + up * 0.11), 0.131 * s, FLASH, 1.36))


static func slug(t: float, speed: float) -> Array:
	var out := []
	_shell(out, Vector3.ZERO, Vector3.FORWARD, 0.46, t, false)
	for i in 17:
		var u := i / 17.0
		var d := Vector3(cos(t * 14.1 - u * TAU), sin(t * 14.1 - u * TAU), 0.0)
		var p := Vector3.BACK * (0.18 + u * minf(1.41, t * speed)) + d * (0.078 + 0.23 * u)
		out.append(VoxelShape.cube(p - UP * u * u * 0.31, 0.086 - 0.045 * u, BLUE if i % 3 else AQUA, 0.62, 1.0, 0.72))
	return out


static func _drip(out: Array, at: Vector3, foot: Vector3, t: float) -> void:
	if not foot.is_finite():
		return
	for j in 4:
		var u := fposmod(t * 1.68 + j * 0.25, 1.0)
		var p := at.lerp(foot, u * u) + Vector3(cos(t * 4.1 + j), 0, sin(j * 2.4)) * (0.14 * u)
		out.append(VoxelShape.cube(p, 0.074, BLUE, 0.47, 1.0, 0.93))
		out.append(VoxelShape.cube(p + UP * 0.046, 0.047, AQUA, 0.79))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	for k: Vector2i in c.trail.cells:
		var p: Vector3 = c.trail.place(k)
		var n: int = c.trail.cells[k].n
		var wave := sin(p.z * 5.82 + p.x * 2.72 - t * 4.8)
		var tint := DARK if n % 3 else SHADE
		var switched: bool = c.path.has(k) and t - c.flashing >= float(c.path[k]) * 0.037
		out.append(VoxelShape.cube(p - UP * (0.083 + 0.008 * wave), 0.215, BLUE if switched else tint, 0.18, 1.0, 1.0))
		if switched:
			for i in 4:
				var at := p + side * (0.084 - i * 0.049) + UP * (0.095 + 0.14 * absf(sin(t * 16.3 + n + i)))
				out.append(VoxelShape.cube(at, 0.079, FLASH if i % 2 else SILVER, 1.26))
		elif n % 3 == 0:
			out.append(VoxelShape.cube(p + side * (wave * 0.06) + UP * 0.031, 0.064, AQUA if n % 5 else STEEL, 0.34))
	for b: Dictionary in c.rack:
		var p: Vector3 = b.at
		for i in 12:
			out.append(VoxelShape.cube(b.foot.lerp(p, i / 12.0), 0.109, STEEL if i % 3 else SHADE, 0.23))
		for i in 7:
			out.append(VoxelShape.cube(p - UP * 0.21 + side * (i - 3) * 0.097, 0.104, BRASS, 0.27))
		_shell(out, p + aim * 0.19, aim, 0.53, t, false)
		_drip(out, p + aim * 0.36, b.foot + aim * 0.36, t + b.n * 0.16)
	if not c.fish.is_empty():
		_shell(out, c.fish.at, c.fish.dir, 0.82, t, true)
		_drip(out, c.fish.at, c.fish.last, t)
	if not c.ray.is_empty():
		for j in 13:
			var u := fposmod(j / 13.0 + t * 1.4, 1.0)
			var p: Vector3 = c.ray.from.lerp(c.ray.to, u)
			_shell(out, p, c.ray.dir, 0.21, t, false)
	if not c.trap.is_empty():
		_shell(out, c.trap.at + UP * 0.05, aim, 0.41, t, false)
		for j in 9:
			out.append(VoxelShape.cube(c.trap.at + side * (j - 4) * 0.124 + UP * 0.043, 0.11, BRASS if j % 2 else STEEL, 0.42))
	for q: Dictionary in c.slugs:
		if not q.link.holds():
			continue
		var at: Vector3 = q.link.at()
		var n: Vector3 = q.link.out()
		_shell(out, at + n * 0.13, n, 0.32, t, false, q.iced)
		if not q.iced:
			_drip(out, at, q.last, t + q.ends)
	if is_instance_valid(c.source) and c.dry_steps(c.source):
		for sole: Vector3 in c.Growth.feet(c.source):
			for j in 10:
				var u := fposmod(j / 10.0 + t * 1.63, 1.0)
				var p := sole + UP * u * 0.41 + side.rotated(UP, u * TAU) * 0.14
				out.append(VoxelShape.cube(p, 0.066, STEEL if j % 3 else AQUA, 0.53))
