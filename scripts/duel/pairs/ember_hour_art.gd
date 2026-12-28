extends RefCounted
## Rekindle is a flying firebird. The ash flashes with the beat of a
## clock tooth. Kiln has heavy amber ribs, slow glass and fast fire.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const SEED := Color("fff6ba")
const GOLD := Color("ffce52")
const BRONZE := Color("b05b23")
const FIRE := Color("ff5915")
const RUBY := Color("e32d21")
const ASH := Color("472234")
const BLACK := Color("221822")
const PALE := Color("ffeabd")
const AMBER := [SEED, GOLD, BRONZE, FIRE]
const COAL := [RUBY, FIRE, ASH, BLACK]
const UP := Vector3.UP


static func mark(oven: bool) -> Dictionary:
	return {"kind":"plaster", "colors":AMBER if oven else [BLACK, FIRE, GOLD], "cold":[BRONZE, ASH],
		"size":0.066, "fill":0.09, "climb_s":0.17, "burn_s":0.24, "linger_s":0.41, "emit":0.65, "top":0.77}


static func _tongue(out: Array, a: Vector3, s: float, t: float) -> void:
	for i in 3:
		var root := a + Vector3.RIGHT.rotated(UP, i * 2.1) * 0.117 * s
		for j in 6:
			var u := j / 6.0
			var p := root + UP * u * (0.68 + 0.155 * sin(t * 19.0 + i * 7.0)) * s
			p += Vector3.RIGHT.rotated(UP, i * 2.1 + t * 2.3 + u * 2.4) * s * u * 0.147
			var c := SEED if i == 0 and j < 3 else (RUBY if j > 3 else FIRE)
			out.append(VoxelShape.cube(p, s * (0.235 - 0.16 * u), c, 0.94 - 0.45 * u))


static func bird(t: float, speed: float) -> Array:
	var out := []
	var beak := Vector3.FORWARD * 0.38
	Draw.line(out, beak, Vector3.BACK * 0.32, 0.21, SEED, 0.99)
	for s: int in [-1, 1]:
		var v := beak
		for i in 6:
			var u := (i + 1) / 6.0
			var tip := Vector3(s * u * 0.52, sin(u * 3.1) * 0.18 + cos(t * 19.0) * u * 0.19, u * 0.42 - 0.24)
			Draw.line(out, v, tip, 0.115, GOLD, 0.94)
			var feather := tip + Vector3(s * -0.037, -0.073, (1.08 - u) * 0.74)
			Draw.line(out, tip, feather, 0.102, FIRE if i % 2 else RUBY, 0.8)
			v = tip
	for i in 23:
		var u := fposmod(i * 0.137 + t * 2.8, 1.0)
		var p := Vector3.RIGHT.rotated(Vector3.FORWARD, i * 2.325 + u * 3.1) * (0.22 - 0.12 * u)
		p.z += 0.29 + u * minf(1.55, speed * 0.072)
		out.append(VoxelShape.cube(p, 0.113 - u * 0.089, GOLD if i % 3 else ASH, 0.55 if i % 3 else 0.02))
	return out


static func _shell(out: Array, a: Vector3, r: float, t: float, k: float, n: int) -> void:
	# Ribs turn slowly around a stationary hot heart. Leave wide
	# windows between them, so the other caster stays visible.
	for i in n:
		var axis := Vector3.RIGHT.rotated(UP, TAU * i / n + t * 0.49)
		var flank := axis.cross(UP)
		var mid := a + axis * r
		for j in 13:
			var v := (j - 6.0) / 6.0
			var angle := v * 1.46
			var p := a + (axis * cos(angle) + UP * sin(angle)) * r + flank * sin(v * 3.0) * 0.098 * r
			var w := clampf(r * 0.093, 0.041, 0.099) * (1.3 - absf(v) * 0.51)
			var c := SEED if (j + floori(t * 5.0)) % 6 == 0 else (BRONZE if j % 2 == 0 else GOLD)
			out.append(VoxelShape.cube(p, w, c if k > 0.16 else ASH, k * 0.66))
		for s: int in [-1, 1]:
			Draw.line(out, mid + UP * r * 0.034, mid + flank * s * r * 0.11 - UP * r * 0.088,
				clampf(r * 0.084, 0.044, 0.089), PALE if k > 0.16 else ASH, k * 0.87)


static func orb(t: float, _speed: float) -> Array:
	var out := []
	_shell(out, Vector3.ZERO, 0.34, t * 3.7, 1.0, 7)
	_tongue(out, -UP * 0.17, 0.63, t)
	return out


static func common(c: Node, out: Array) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	for q: Dictionary in c.bursts:
		var u := clampf((t - float(q.born)) / 0.43, 0.0, 1.0)
		_tongue(out, q.at, float(q.r) * (1.9 - u * 1.73), t)
		for j in 8:
			var radial := Vector3.RIGHT.rotated(UP, j * 2.37)
			var p: Vector3 = q.at + (UP * (sin(PI * u) * 0.93 + 0.24) + radial * u * 1.08) * float(q.r)
			out.append(VoxelShape.cube(p, (1.0 - u) * 0.11, PALE if j % 2 else FIRE, 0.82))
	for q: Dictionary in c.flashes:
		var u := clampf((t - float(q.born)) / 0.44, 0.0, 1.0)
		for i in 13:
			var along := d.rotated(UP, (i - 6.0) * 0.143 if q.cone else TAU * i / 13.0)
			var p: Vector3 = q.at - UP * (0.4 + sin(i * 2.31) * 0.19) + along * float(q.r) * u
			Draw.line(out, p - along * 0.38, p + UP * 0.063, 0.089, GOLD if c.oven else FIRE, 1.0 - u * 0.77)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var part: VoxelPart = arm.fore
			if is_instance_valid(part) and not part.severed and not part.missing:
				var p := part.to_global(-UP * part.half_ext.y)
				if c.oven:
					_shell(out, p, 0.18, t, 0.84, 4)
				_tongue(out, p, 0.65, t)
				if not c.oven:
					_tooth(out, p + UP * 0.19, t, 0.26)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var prev := a
		for i in 29:
			var u := (i + 1) / 29.0
			var p := a.lerp(b, u) + UP * 0.068 * sin(t * 22.0 - u * 39.0)
			Draw.line(out, prev, p, 0.079, GOLD if c.oven or i % 2 else FIRE, 0.86)
			prev = p
			if i % 4 == 1:
				_tongue(out, p, 0.35, t)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.054
		var side := d.cross(UP)
		for s: int in [-1, 1]:
			var apex := a + d * s * float(c.trap.r) * 0.69
			for n: int in [-1,1]:
				Draw.line(out, a, apex + side * n * 0.57, 0.081, GOLD if c.oven else RUBY, 0.74)
			Draw.line(out, apex + side * 0.57, apex - side * 0.57, 0.098, PALE, 0.73)
		if t >= float(c.trap.arm):
			_tongue(out, a, 0.63, t)
		else:
			_tooth(out, a, t, 0.55)
	for q: Dictionary in c.line:
		var a: Vector3 = q.at
		var up := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
		if c.oven and not q.post:
			_furnace(out, a, d.cross(UP), up, 0.79, t)
			continue
		var h := 0.28 + up * (1.14 if not q.post else 2.13)
		for s: int in [-1, 1]:
			var foot := a + d.cross(UP) * s * 0.28 + UP * 0.068
			Draw.line(out, foot, a + UP * h, 0.069, GOLD if c.oven else BRONZE, 0.76 * up)
		if q.has("lit"):
			_tongue(out, a + UP * 0.056, 1.81, t)
		else:
			_tooth(out, a + UP * 0.27, t, 0.48)


# A row of fireboxes winds up from its feet. The lintel stays open
# in the middle so you can see a running opponent through the grate.
static func _furnace(out: Array, foot: Vector3, side: Vector3, up: float, power: float, t: float) -> void:
	var hot := up * power
	var crown := foot + UP * (1.77 * up)
	for sign_x: int in [-1, 1]:
		var dx := side * sign_x
		var elbow := foot + dx * 0.32 + UP * (1.21 * up)
		Draw.line(out, foot + dx * 0.24, elbow, 0.106, BLACK, 0.05)
		Draw.line(out, elbow, crown + dx * 0.15, 0.125, BRONZE, hot * 0.8)
		Draw.line(out, crown + dx * 0.15, crown, 0.107, GOLD, hot)
		out.append(VoxelShape.cube(elbow, 0.144, RUBY, hot))
		var coal := foot.lerp(elbow, fposmod(t * 1.37 + sign_x * 0.26, 1.0))
		out.append(VoxelShape.cube(coal, 0.094, SEED, hot))
	if power > 0.5:
		_tongue(out, foot + UP * 0.053, 0.84 * up, t)


static func _tooth(out: Array, a: Vector3, t: float, r: float) -> void:
	var d := Vector3.RIGHT.rotated(UP, floorf(t * 6.0) * TAU / 12.0)
	Draw.line(out, a, a + d * r + UP * 0.076, 0.066, GOLD, 0.93)
	Draw.line(out, a, a - d * r * 0.44 + UP * 0.093, 0.067, FIRE, 0.87)
	out.append(VoxelShape.cube(a + d * r + UP * 0.081, 0.108, PALE, 0.94))


static func ticks(c: Node, out: Array) -> void:
	var t := float(c.age)
	for q: Dictionary in c.wick:
		if not q.at.is_finite():
			continue
		var at: Vector3 = q.at + UP * 0.083
		if q.kind in ["cloth", "skin"]:
			at -= q.dir * 0.079
		else:
			for i in 7:
				var d := Vector3.RIGHT.rotated(UP, i * 2.34)
				var p := at + d * (0.12 + fposmod(i * 0.13, 0.18))
				out.append(VoxelShape.cube(p, 0.146, ASH if i % 2 else BLACK, 0.04))
		var remaining := float(q.due) - t
		_tooth(out, at, t, clampf(float(q.r) * 0.41, 0.21, 0.51))
		if remaining < 0.21:
			_tongue(out, at, 0.43, t)
	if c.dark_until > 0.0 and is_instance_valid(c.source):
		_tooth(out, c.source.torso.global_position + UP * 0.35, t, 0.26)


static func kiln(c: Node, out: Array) -> void:
	var t := float(c.age)
	var power := 0.08 if c.water_hits > 1 else (0.29 if t < float(c.silent_at) else 0.92)
	for q: Dictionary in c.walls:
		var r := float(q.r)
		if q.shape == "wall":
			var bays := clampi(roundi(q.a.distance_to(q.b) / 0.77), 1, 9)
			var side: Vector3 = c.flat_aim().cross(UP)
			for i in bays + 1:
				var hearth: Vector3 = q.a.lerp(q.b, float(i) / bays) - UP * 0.97
				_furnace(out, hearth, side, 1.0, power, t + i * 0.13)
			continue
		var steps := mini(8, ceili(q.a.distance_to(q.b) / (r * 1.76)))
		for i in steps + 1:
			var a: Vector3 = q.a.lerp(q.b, float(i) / maxi(steps, 1))
			_shell(out, a, r, t, power, 5 if steps > 0 else 11)
			if power > 0.5:
				for j in (2 if steps > 0 else 6):
					var d := Vector3.RIGHT.rotated(UP, j * 2.371 + t * 0.53)
					var foot := a + d * r * 0.68 - UP * minf(0.73, r * 0.53)
					_tongue(out, foot, minf(1.27, 0.81 * r), t + i * 0.07 + j * 0.33)


static func burning(c: Node) -> Array:
	var out := []
	if c.oven and not c.walls.is_empty() and c.water_hits < 2 and c.age >= c.silent_at:
		var q: Dictionary = c.walls[0]
		out.append({"at":q.a.lerp(q.b, 0.5), "c":FIRE, "e":1.3 + 0.21 * sin(c.age * 13.0), "r":float(q.r) + 1.6})
	for q: Dictionary in c.bursts.slice(-2):
		out.append({"at":q.at, "c":GOLD if c.oven else FIRE, "e":0.9, "r":1.79})
	return out
