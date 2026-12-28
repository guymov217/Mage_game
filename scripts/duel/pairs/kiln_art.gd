extends RefCounted
## Gold seal stamped once, wet ribbons and handprints, split slate and mica.
const UP := Vector3.UP
const GOLD := Color("ffca4c")
const SLATE := Color("536479")
const BRICK := Color("b34e32")
const OCHRE := Color("f38e51")
const MUD := [Color("572d2a"), Color("80392a"), BRICK, OCHRE]
const IVORY := [Color("8b6552"), Color("c49174"), Color("f7c997"), Color("ffe4b8")]
const ROCK := [Color("30384e"), SLATE, Color("929caa"), Color("c7d1ca")]
const STREAM := [Color("126697"), Color("27cfde"), Color("98fff4"), Color("f3fff9")]


static func look(clay: bool) -> Dictionary:
	return {"chunks":MUD if clay else ROCK, "sparks":[GOLD, IVORY[3]], "light":GOLD, "n":14}


static func imprint(clay: bool) -> Dictionary:
	return {"kind":"plaster", "colors":MUD if clay else ROCK, "cold":IVORY if clay else [SLATE, ROCK[2]], "emit":0.38,
		"size":0.062, "fill":0.19, "climb_s":0.16, "top":0.65, "burn_s":0.27, "linger_s":0.81}


static func flight(t: float, speed: float, clay: bool) -> Array:
	var out := []
	if not clay:
		for x in range(-2, 3):
			for y in range(-2, 3):
				for z in range(-2, 3):
					var a := Vector3(x, y, z)
					if a.length_squared() > 7:
						continue
					var p := a.rotated(Vector3.RIGHT, t * 6.4) * 0.08
					out.append(VoxelShape.cube(p, 0.104, GOLD if x - y == 1 and z != 0 else ROCK[absi(y + z) % 3], 0.44))
	var colors := STREAM if clay else ROCK
	for i in 43:
		var u := fposmod(t * 3.2 + float(i) / 43, 1.0)
		var a := Vector3.RIGHT.rotated(Vector3.BACK, u * TAU * 3.0 + t * 5.0)
		var p := Vector3.BACK * u * clampf(speed * 0.061, 0.76, 1.41) + a * (0.098 + 0.127 * u)
		out.append(VoxelShape.cube(p, 0.134 - 0.072 * u, GOLD if i % 7 == 0 else colors[i % 4], 0.91))
		if clay:
			out.append(VoxelShape.cube(p - a * 0.106, 0.112 - 0.057 * u, colors[(i + 2) % 4], 0.79))
	return out


static func seal(out: Array, at: Vector3, side: Vector3, up: Vector3, radius: float, t: float) -> void:
	var peak := at + up * radius
	var a := at - up * radius * 0.61 + side * radius * 0.96
	var b := at - up * radius * 0.61 - side * radius * 0.96
	for i in 10:
		var u := i * 0.1
		for p: Vector3 in [peak.lerp(a, u), a.lerp(b, u), b.lerp(peak, u)]:
			out.append(VoxelShape.cube(p, radius * 0.23, GOLD, 1.31 + 0.61 * sin(t * 6.2 + u * 3.5)))
		out.append(VoxelShape.cube(at + side * (u - 0.45) * radius * 1.84, radius * 0.19, IVORY[3], 1.45))


static func patch(out: Array, at: Vector3, dir: Vector3, r: float, t: float, clay: bool, hard: bool, seed_: int) -> void:
	var side := dir.cross(UP).normalized()
	var colors := (IVORY if hard else MUD) if clay else ROCK
	var u := clampf(t * 4.3, 0.0, 1.0)
	var n := 5 if r > 1.23 else 4
	var width := r / n
	for i in range(-n, n+1):
		var right := side * (i * width + 0.15 * width * sin(seed_ + i * 3.17))
		for j in range(-n, n+1):
			var code := absi(hash(Vector2i(i + seed_, j)))
			if i * i + j * j > (n * n + code % 6) * u or code % 11 == 3:
				continue
			var height := (0.035 if clay else 0.083) + (code % 7) * 0.0057
			if not hard and clay:
				height += 0.027 * sin(i * 1.82 - t * 3.3 + j * 0.51)
			var p := at + right + dir * (j * width + width * 0.18 * (i % 2)) + UP * (height - 0.5 * width)
			out.append(VoxelShape.cube(p, width * 1.08, colors[code % 3], 0.37))
			if code % 7 == 1:
				var glint: Color = STREAM[2] if clay and not hard else colors[3]
				out.append(VoxelShape.cube(p + UP * width * 0.58, width * 0.163, glint, 0.92))
	if t < 0.54:
		seal(out, at + UP * (0.54 + t * 0.33), side, UP, 0.31 * (1.0 - t), t)


static func print_foot(out: Array, a: Vector3, dir: Vector3, hard: bool) -> void:
	var side := dir.cross(UP)
	for j in range(-3, 4):
		for x in [-1, 1]:
			var width := 0.044 if j < 0 else 0.028
			var p := a + dir * j * 0.061 + side * float(x) * width + UP * 0.119
			out.append(VoxelShape.cube(p, 0.076, IVORY[0] if hard else MUD[0], 0.24))
			out.append(VoxelShape.cube(p + side * float(x) * 0.065 + UP * 0.04, 0.064, IVORY[2] if hard else OCHRE, 0.51))


static func garment(c: Node, out: Array, s: Dictionary) -> void:
	if not is_instance_valid(s.p):
		return
	var p: VoxelPart = s.p
	var time := float(c.age) - float(s.born)
	var colors := (IVORY if s.baked else MUD) if c.wet else ROCK
	var a: Vector3 = p.to_global(s.lp)
	var n := p.global_position.direction_to(a)
	if n.is_zero_approx():
		n = -c.flat_aim()
	var side := n.cross(UP).normalized() if absf(n.y) < 0.91 else Vector3.RIGHT
	var down := n.cross(side)
	var slide := float(s.get("sag", 0.0))
	if time < 0.45:
		seal(out, a + n * 0.16, side, -down, 0.21, time)
	if c.full and not s.a.is_empty():
		var data: Dictionary = s.a.ad
		var stride := maxi(1, ceili(float(data.on.size()) / 135.0))
		for i in range(0, data.on.size(), stride):
			if data.on[i]:
				var pt: Vector3 = p.to_global(data.pts[i]) - UP * slide * 0.49
				out.append(VoxelShape.cube(pt, 0.081, colors[i % 3], 0.48))
	for i in range(-3, 4):
		for j in range(-3, 4):
			if i*i + j*j > 11:
				continue
			var pt := a + side * i * 0.049 + down * j * 0.058 + n * 0.061
			if c.wet and not s.baked:
				pt -= UP * (slide * 0.51 + 0.047 * (1.0 + sin(i * 3.17 + time * 2.4)) * maxf(0.0, float(j) / 3.0))
			out.append(VoxelShape.cube(pt, 0.064, colors[absi(i*2+j) % 3], 0.48))
		if c.wet and not s.baked and i % 2:
			var u := fposmod(time * 1.31 + i * 0.76, 1.0)
			out.append(VoxelShape.cube(a + side*i*0.041 - UP * (u*u*0.56 + slide*0.4), 0.062 - 0.028*u, OCHRE, 0.62))
	for lp: Vector3 in s.dents:
		for i in 8:
			var d := side.rotated(n, i * TAU / 8.0)
			out.append(VoxelShape.cube(p.to_global(lp) + n * 0.123 + d * 0.086, 0.059, colors[0 if i % 3 else 3], 0.65))


## Each live row grows from its own warning. These sketches stay open
## so only real packed debris reads as solid cover.
static func kiln_row(out: Array, c: Node, q: Dictionary, dir: Vector3, armed: bool) -> void:
	var a: Vector3 = q.at
	var side := dir.cross(UP).normalized()
	var time := float(c.age) - float(q.born)
	var windup := clampf(time / maxf(0.01, float(q.due) - float(q.born)), 0.0, 1.0)
	var salt := int(roundf(a.dot(side) * 5.0))
	var step := time * 4.5 + salt * 2.72
	var rise := 0.72 + 0.28 * windup if not armed else 0.72 + 0.14 * cos(step)
	if c.wet and not c.full:
		# Clay. A curling spray breaks into ochre drops on the landing side.
		for i in 16:
			var u := fposmod(i / 16.0 + time * 0.87, 1.0)
			var arc := sin(u * PI)
			var centre := a + side * (u - 0.5) * 0.77 + dir * (u - 0.5) * 0.23
			var tip := centre + UP * (0.095 + arc * 0.64 * rise)
			var color: Color = STREAM[1 + i % 2] if u < 0.63 else MUD[2 + i % 2]
			out.append(VoxelShape.cube(tip, 0.092 - u * 0.022, color, 1.05))
			if i % 2 == 0:
				out.append(VoxelShape.cube(centre - dir * 0.07 + UP * (0.1 + arc * 0.39 * rise), 0.066, STREAM[0], 0.71))
		return
	if c.wet:
		# Daub. Staggered bricks gather out of the dust. A solid berm still
		# depends on a free piece. Leave gaps even at the crest.
		for i in 3:
			var lift := fposmod(time * 0.64 + i / 3.0 + salt * 0.23, 1.0)
			var mid := a + side * (i - 1) * 0.27 + UP * (0.12 + lift * rise * 0.87)
			for j in range(-1, 2):
				var p := mid + side * 0.082 * j + dir * (0.05 * sin(step + i))
				out.append(VoxelShape.cube(p, 0.088, MUD[2 + absi(j)], 0.82))
				out.append(VoxelShape.cube(p + UP * 0.082, 0.079, IVORY[1 + int(j == 0)], 0.68))
			out.append(VoxelShape.cube(mid - UP * 0.107, 0.067, GOLD, 1.16))
		return
	if not c.full:
		# Fossil. Two broken slate jaws turn inward at ankle height.
		for j: int in [-1, 1]:
			var foot := a + side * j * 0.28
			for i in 7:
				var u := i / 6.0
				var inward := u * u * (0.065 + 0.115 * windup)
				var tip := foot - side * j * inward + UP * (0.073 + 0.41 * u * rise)
				out.append(VoxelShape.cube(tip, 0.127 - u * 0.067, GOLD if i == 6 else ROCK[i % 3], 0.75))
				if i < 5:
					out.append(VoxelShape.cube(tip + dir * 0.066, 0.077, ROCK[2], 0.53))
		return
	# Petrify. A cascade of inset paving stones locks into a low tread.
	for i in range(-1, 2):
		var u := 0.5 + 0.5 * sin(step + i * 1.42)
		var mid := a + side * (i * 0.241) + UP * (0.107 + u * 0.18 * rise)
		for j in range(-1, 2):
			var p := mid + dir * j * 0.199
			out.append(VoxelShape.cube(p, 0.211, ROCK[1 + absi(j)], 0.39))
			out.append(VoxelShape.cube(p + UP * 0.096, 0.073, GOLD if i == 0 else IVORY[3], 1.06))


static func plot(c: Node, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var age := float(c.age)
	if not c.trap.is_empty():
		seal(out, c.trap.at + UP * 0.069, dir.cross(UP), dir, 0.42, age)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for j: int in [-1, 1]:
			var p: Vector3 = c.source.torso.global_position + dir.cross(UP) * float(j) * 0.42
			seal(out, p + UP * 0.06 * sin(j + age * 3.7), dir.cross(UP), UP, 0.15, age)
	if not c.jet.is_empty():
		for i in 66:
			var u := fposmod(i / 66.0 + age * 1.65, 1.0)
			var p: Vector3 = c.jet.from.lerp(c.jet.to, u)
			var wave := dir.cross(UP).rotated(dir, u * TAU * 6.0 - age * 3.61)
			out.append(VoxelShape.cube(p + wave * 0.11, 0.087, GOLD if i % 3 == 0 else (STREAM[1] if c.wet else ROCK[2]), 0.84))
	for q: Dictionary in c.marks:
		if c.spec.form == "wall":
			kiln_row(out, c, q, dir, false)
		else:
			seal(out, q.at + UP * 0.071, dir.cross(UP), dir, 0.31, age)
	for q: Dictionary in c.fields:
		if c.spec.form == "wall":
			kiln_row(out, c, q, dir, true)
		patch(out, q.at, dir, float(q.radius), age - float(q.t), c.wet, q.hard, int(q.at.x * 19.0 + q.at.z * 13.0))
		for a: Vector3 in q.trace:
			print_foot(out, a, dir, q.hard)
	for s: Dictionary in c.stains.values():
		garment(c, out, s)
