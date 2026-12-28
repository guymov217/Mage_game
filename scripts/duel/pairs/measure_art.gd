extends RefCounted
## A graduated brass rim travels with the swelling bodies. The other order
## leaves the pink jaws of a caliper around the target instead.
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const ROSE := Color("ff759f")
const BRASS := Color("f9bc5b")
const HOT := [Color("be381f"), Color("ff731e"), Color("ffc347"), Color("fff0b0")]
const SURF := [Color("174986"), Color("158dc2"), Color("58dfed"), Color("dbfaff")]
const ASH := Color("452433")


static func colors(wet: bool) -> Array:
	return SURF if wet else HOT


static func release(wet: bool) -> Dictionary:
	return {"chunks":colors(wet), "sparks":[ROSE, BRASS], "light":colors(wet)[1], "n":14}


static func pay(wet: bool) -> Dictionary:
	return {"kind":"plaster" if wet else "smoulder", "colors":colors(wet), "cold":[BRASS, ROSE],
		"emit":0.86, "fill":0.145, "climb_s":0.14, "burn_s":0.36, "linger_s":0.64, "size":0.063, "top":0.84}


static func _put(out: Array, at: Vector3, w: float, tint: Color, light := 0.58) -> void:
	if out.size() < 808 and w > 0.002:
		out.append(VoxelShape.cube(at, w, tint, light, 0.87, 0.5))


static func _tick(out: Array, at: Vector3, x: Vector3, y: Vector3, r: float, n: int, phase: float) -> void:
	for i in n:
		var a := TAU * i / n + phase
		var d := x * cos(a) + y * sin(a)
		_put(out, at + d * r, r * 5.63 / n, BRASS if i % 4 else ROSE, 1.13)
		if i % 4 == 0:
			_put(out, at + d * r * 1.19, 0.16 * r, HOT[3], 1.27)


static func tongue(out: Array, at: Vector3, height: float, t: float) -> void:
	for j: int in [-1, 0, 1]:
		for i in 6:
			var u := i / 6.0
			var x := 0.11 * j * (1.0 - u) + u * sin(t * 9.0 + u * 6.1 + j) * 0.091
			var p := at + Vector3(x, u * (0.93 + 0.13 * cos(t * 11.0 + j) - absf(j)*0.19), j * 0.076) * height
			_put(out, p, height * (0.244 - 0.166 * u), HOT[(i + abs(j)) % 4], 0.68 + 0.87 * u)


static func globe(out: Array, at: Vector3, r: float, t: float) -> void:
	for j in 5:
		var angle := j * TAU / 5.0 + t * 0.42
		var spoke := X.rotated(UP, angle)
		for i in 10:
			var b := PI * i / 10.0
			var p := at + (spoke * sin(b) + UP * cos(b)) * r * (0.96 + 0.062 * sin(j + i + t * 8.0))
			_put(out, p, r * (0.157 if i % 3 else 0.21), SURF[(i + j) % 4], 0.83)
		var u := fposmod(j * 0.39 + t * 1.3, 1.0)
		_put(out, at + (spoke * 0.56 + UP * (u * 1.48 - 0.73)) * r, r * 0.151, SURF[3], 1.16)
	_tick(out, at, X, Z, r * 1.08, 24, t * 0.29)


static func foam(out: Array, at: Vector3, velocity: Vector3, deep: bool, t: float) -> void:
	for j: int in [-1, 1]:
		for i in 8:
			var phase := fposmod(i * 0.211 + t * 1.79, 1.0)
			var dir := X.rotated(UP, i * 0.73 + j)
			var p := at + X * j * 0.16 + dir * 0.21 * phase
			p += UP * (0.043 + sin(phase * PI) * (0.34 if deep else 0.119))
			_put(out, p - velocity * phase * 0.13, 0.104 - 0.063 * phase, SURF[2 + i % 2], 0.71)


static func flight(t: float, r: float, wet: bool, body: bool, still: bool) -> Array:
	var out := []
	var time := 0.0 if still else t
	var shade := colors(wet)
	for j in 7:
		var a := TAU * j / 7.0 + time * 1.66
		var spoke := X * cos(a) + UP * sin(a)
		for i in 6:
			var u := (i + 0.39) / 6.0
			var p := (spoke * sin(PI * u) - Z * cos(PI * u)) * r * 0.83
			_put(out, p, r * 0.48, shade[(i + j * 2) % 4], 0.78 + 0.51 * sin(PI * u))
		for i in 7:
			var u := i / 6.0
			var p := spoke * (0.63 - 0.36 * u) + Z * (0.41 + 2.39 * u)
			p += UP * (0.16 * sin(j + time * 7.4) + (-0.47 if wet else 0.65)) * u
			_put(out, p * r, r * (0.38 - u * 0.27), shade[3 - (i + j) % 4], 0.52)
	_put(out, Vector3.ZERO, r * 1.14, shade[2], 1.13)
	if body:
		_tick(out, Vector3.ZERO, X, UP, r * 1.23, 20, time * 1.04)
	else:
		for j: float in [-1.0, 1.0]:
			for i in 5:
				_put(out, r * (X * j * (1.04 + 0.09 * i) + Z * (i - 1) * 0.39), r * 0.31, ROSE, 1.06)
	return out


static func logs(out: Array, q: Dictionary, x: Vector3, time: float) -> void:
	var w := float(q.w) * 0.314
	for j: int in [-1, 0, 1]:
		var root: Vector3 = q.at + x * j * w
		var rows := clampi(ceili(q.h / w), 2, 15)
		for i in rows:
			var p := root + UP * ((i + 0.5) / rows * float(q.h))
			_put(out, p, w * 1.08, ASH if (i + j) % 3 else Color("8f4636"), 0.09)
			if i % 3 == 1:
				_put(out, p - x.cross(UP) * w * 0.45, w * 0.39, HOT[1], 1.09)
		tongue(out, root + UP * q.h, 0.45 + j * 0.087, time + j)


# A paired notch at each lip of the real sweep. The warning is
# interrupted wherever the aim could not seat a section on the ground.
static func _lip(out: Array, foot: Vector3, x: Vector3, z: Vector3, reach: float, wet: bool, ready: bool) -> void:
	var shade: Color = SURF[2] if wet else HOT[2]
	for side: int in [-1, 1]:
		var at := foot + UP * 0.064 + z * (side * (reach - 0.089))
		_put(out, at, 0.119, shade if ready else BRASS, 0.88)
		for j: int in [-1, 1]:
			_put(out, at + x * (0.126 * j) - z * (0.103 * side), 0.095, shade, 0.66)


# Charred forked shoots announce the height of the plank. Once it
# rises, Fuelwood.details draws only real, surviving timbers. A failed
# placement leaves only the low cinders of the fleeting contact zone.
static func _kindling(out: Array, a: Vector3, x: Vector3, k: float, rise: float, t: float) -> void:
	var high := 1.26 * k * (0.4 + 0.29 * rise)
	for i: int in 8:
		var u := float(i) / 7.0
		_put(out, a + UP * (0.077 + u * high), 0.164 - 0.044 * u, ASH if i % 3 else HOT[1], 0.32)
	for j: int in [-1, 1]:
		var root := a + UP * high * (0.48 if j > 0 else 0.23)
		for i: int in 5:
			var u := float(i + 1) / 5.0
			var b := root + x * (j * 0.36 * u) + UP * (0.31 * high * u + 0.05)
			_put(out, b, 0.127, BRASS if i == 4 else HOT[0], 0.74)
			if i == 4:
				_put(out, b + UP * 0.131, 0.114, HOT[3], 1.08)
	var ember := a + UP * (high + 0.23)
	_put(out, ember, 0.147, HOT[2], 1.03)
	_put(out, ember + UP * 0.151 + x * (0.071 * sin(t * 4.7)), 0.112, HOT[3], 1.26)


# Broken, wind-bent flames. Before the field can burn a passer the
# tongues lean into a low bank of coals. No opaque centre or wood.
static func _firebreak(out: Array, a: Vector3, x: Vector3, z: Vector3, k: float, bright: bool, t: float) -> void:
	for i: int in 7:
		_put(out, a + x * (0.14 * (i - 3)) + UP * 0.089, 0.153, HOT[1] if i % 2 else ASH, 0.51)
	for j: int in (3 if bright else 2):
		var root := a + x * (-0.37 + 0.31 * j) + z * ((j - 1) * 0.066)
		var high := k * (0.91 if j == 1 else 0.62) if bright else (0.48 if j == 1 else 0.72) * k
		var n := 12 if bright else 7
		for i: int in n:
			var u := float(i + 1) / n
			var curl := 0.083 * sin(u * 6.7 + t * 4.2 + j * 0.86)
			var lean := 0.14 if bright else 0.43
			var b := root + UP * (0.105 + high * u) + x * ((lean + curl) * u)
			var sz := lerpf(0.224 if bright else 0.164, 0.103, u)
			_put(out, b, sz, HOT[2 if bright else 1] if i < n - 1 else HOT[3], 0.76 + u * 0.54)
			if bright and i < 7:
				_put(out, b - x * (0.127 - u * 0.082), sz * 0.76, HOT[3], 1.14)


# A low travelling crest and a marked depth staff. The size step
# changes the wader, not the height of the water.
static func _tide_rule(out: Array, a: Vector3, x: Vector3, z: Vector3, small: bool, live: bool, t: float) -> void:
	for i: int in 11:
		var u := float(i) / 10.0
		var h := 0.117 + (0.193 if live else 0.121) * (1.0 + sin(u * 6.1 - t * 4.3)) * 0.5
		var crest := a + x * ((u - 0.5) * 0.99) + UP * h
		_put(out, crest, 0.138, SURF[3] if i % 4 == 2 else SURF[2], 0.99)
		if live:
			_put(out, crest - UP * 0.118, 0.153, SURF[1], 0.56)
			_put(out, crest - z * 0.17 - UP * 0.062, 0.113, SURF[2], 0.63)
	var post := a + x * 0.318 + z * 0.096
	for i: int in 6:
		var b := post + UP * (0.09 + i * 0.12)
		_put(out, b, 0.119, BRASS if i % 2 else SURF[0], 0.63)
		if i % 2 == 1:
			_put(out, b - x * (0.156 if i == 5 else 0.112), 0.104, ROSE if i == (5 if small else 1) else SURF[3], 0.92)


# An open crest with a suspended drop. Only the paid contact can
# close a globe around a wizard. Small water has no trapping crown.
static func _undertow(out: Array, a: Vector3, x: Vector3, z: Vector3, k: float, crown: bool, ready: bool, t: float) -> void:
	var h := (0.66 + k * 0.48) if crown else k * 0.52
	for j: int in [-1, 1]:
		var n := 13 if crown else 7
		for i: int in n:
			var u := float(i) / (n - 1)
			var width := 0.146 + 0.276 * sin(u * PI * 0.96)
			var y := 0.078 + u * h
			var b := a + x * (j * width) + UP * y + z * (0.05 * sin(t * 3.1 + u * 5.1))
			_put(out, b, 0.157, SURF[3 if i == n - 1 else 2], 0.97)
			if ready and i > 1:
				_put(out, b - x * (j * 0.098) + z * 0.096, 0.114, SURF[1], 0.58)
	if crown:
		var drop := a + UP * (0.078 + h * (0.53 + 0.046 * sin(t * 4.5)))
		_put(out, drop, 0.225, SURF[1], 0.68)
		_put(out, drop - UP * 0.138, 0.126, SURF[3], 1.27)
		_put(out, drop + UP * 0.142, 0.124, BRASS, 0.92)


static func _wall(out: Array, c: Node, q: Dictionary, order: String, x: Vector3, z: Vector3, t: float, opened: bool) -> void:
	var rise := 1.0 if opened else clampf((float(c.age) - float(q.born)) / maxf(0.001, float(q.due) - float(q.born)), 0.0, 1.0)
	var k: float = float(q.measure) if opened else c.ratio(0.0 if c.reverse else float(c.cfg.arm_s)) * (0.79 + 0.21 * rise)
	var ready: bool = opened and (not c.distance_body or c.reverse or k >= 1.56)
	_lip(out, q.at, x, z, float(q.r), c.wet, ready)
	match order:
		"fire+size":
			if not opened:
				_kindling(out, q.at, x, c.step_k(), rise, t)
		"size+fire":
			_firebreak(out, q.at, x, z, k, opened and k >= 1.53, t)
		"water+size":
			_tide_rule(out, q.at, x, z, c.reverse, opened, t)
		"size+water":
			var crown: bool = not opened or k > Tuning.f("combo.engulf.min_scale")
			_undertow(out, q.at, x, z, k, crown, ready, t)


static func paint(c: Node, out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP)
	var palette := colors(c.wet)
	for q: Dictionary in c.changes.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var torso: Vector3 = q.f.torso.global_position
			if q.feet and is_instance_valid(q.p):
				torso = q.p.global_position
			var radius: float = (0.245 if q.feet else 0.49) * q.k
			for j: int in [-1, 1]:
				for i in 9:
					var a := (i - 4.0) * 0.174
					var d := x * cos(a) * j + UP * sin(a)
					var pulse := 0.07 * sin(t * 5.3) * (1.0 if q.k > 1.0 else -1.0)
					_put(out, torso + d * (radius + pulse), 0.083 if i % 4 else 0.117, BRASS if i % 2 else ROSE, 0.91)
	for q: Dictionary in c.pops:
		var u := clampf((c.age - q.born) / 0.48, 0.0, 1.0)
		if u < 0.91:
			_tick(out, q.at, x, UP, float(q.k) * (0.37 if c.quiet else 0.12 + u * 0.51), 16, 0.0)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) * 4.5), 6, 65)
		for i in n:
			var u := (i + fposmod(t * 5.6, 1.0)) / n
			var point := a.lerp(b, u)
			var k: float = c.at_range(a.distance_to(point))
			for j: int in [-1, 0, 1]:
				_put(out, point + x * k * j * 0.31, k * 0.139, palette[(i + abs(j)) % 4], 0.91)
			if i % 12 == 9:
				_tick(out, point, x, UP, 0.39 * k, 12, 0.0)
	var warning: Array = c.marks.duplicate()
	var wall_key := ""
	if c.spec.form == "wall":
		var order: String = c.spec.subject + "+" + c.spec.payload
		if order in ["fire+size", "size+fire", "water+size", "size+water"]:
			wall_key = order
	if not c.trap.is_empty():
		warning.append(c.trap)
	for q: Dictionary in warning:
		if not wall_key.is_empty():
			_wall(out, c, q, wall_key, x, z, t, false)
			continue
		for j in 3:
			var d := x.rotated(UP, j * TAU / 3.0)
			for i in 7:
				_put(out, q.at + UP * 0.054 + (d * (0.25 + 0.091 * i) + d.cross(UP) * sin(i * 0.57) * 0.19) * float(q.r), 0.118, ROSE if i < 3 else palette[i % 4], 0.81)
	for q: Dictionary in c.fields:
		if not wall_key.is_empty():
			_wall(out, c, q, wall_key, x, z, t, true)
			continue
		var k: float = q.measure
		var tall: bool = c.spec.form in ["raise", "wall"]
		var h: float = (1.45 if c.spec.form == "raise" else 0.94) * k if tall else k * 0.44
		if c.wet:
			for j: int in [-1, 1]:
				for i in 9:
					var u := i / 8.0
					var p: Vector3 = q.at + UP * (0.05 + h * sin(u * PI * 0.84))
					p += x * j * (0.13 + u * 0.47) + z * (0.109 * cos(u * PI + t * 5.08))
					_put(out, p, 0.131 + u * 0.092, palette[i % 4], 0.78)
			foam(out, q.at, z * 1.13, false, t)
		else:
			for j in 3:
				var d := x.rotated(UP, j * TAU / 3.0)
				tongue(out, q.at + d * float(q.r) * 0.39, h * (1.0 - 0.11 * j), t + j)
		if c.distance_body:
			_tick(out, q.at + UP * h * 0.61, x, z, 0.28 + float(q.r) * 0.28, 16, t * 0.45)
	if c.coat > 0.0:
		var arm: Vector3 = c.ev.caster.tip()
		_tick(out, arm, x, UP, c.mantle_k * 0.151, 16, t * 0.35)
		if c.wet:
			globe(out, arm, c.mantle_k * 0.112, t)
		else:
			tongue(out, arm, c.mantle_k * 0.31, t)
