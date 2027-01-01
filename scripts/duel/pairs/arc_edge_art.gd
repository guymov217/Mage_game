extends RefCounted
## Pure Edge is a flat violet bow with paired gold leads. Unlace has a
## vertical white rim, copper stitches and two loose ends after impact.
const GLASS := [Color("342859"), Color("785bd1"), Color("b495ff"), Color("e3ccff")]
const PEARL := Color("fffdf1")
const GOLD := Color("ffe879")
const COPPER := Color("ec8454")
const UP := Vector3.UP


static func _it(out: Array, p: Vector3, s: float, col: Color, shine := 0.41) -> void:
	if s > 0.009:
		out.append(VoxelShape.cube(p, s, col, shine, 0.91, 0.89))


static func _spine(out: Array, a: Vector3, b: Vector3, width: float, col: Color) -> void:
	var n := clampi(ceili(a.distance_to(b) / width), 1, 94)
	for i in n + 1:
		_it(out, a.lerp(b, float(i) / n), width, col)


static func _bow(out: Array, a: Vector3, d: Vector3, axis: Vector3, r: float, t: float, locked: bool) -> void:
	var edge := GOLD if locked else COPPER
	var n := 11
	var width := r / float(n) * 1.13
	for i in range(-n, n + 1):
		var k := float(i) / n
		var p := a + axis * k * r + d * r * (0.21 - k * k * 0.72)
		var glint := 0.5 + 0.5 * cos(k * 4.6 + t * 14.0)
		_it(out, p, width, edge.lerp(PEARL, glint), 0.85)
		if absf(k) < 0.93:
			_it(out, p - d * width, width * 1.02, GLASS[3 if locked else 2])
			_it(out, p - d * width * 2.0, width, GLASS[1])
		if i % 3 == 0:
			_it(out, p - d * width * 3.3, width * 0.71, GLASS[3], 0.68)


static func dull(t: float, _speed: float) -> Array:
	var out := []
	for i in 15:
		var k := i * 2.39996
		var z := 1.0 - 2.0 * (i + 0.5) / 15.0
		var r := sqrt(maxf(0.0, 1.0 - z * z))
		var p := Vector3(r * cos(k + t * 4.1), r * sin(k + t * 4.1), z)
		_it(out, p * 0.105, 0.077, GLASS[1 + i % 3])
	_it(out, Vector3.ZERO, 0.11, PEARL, 0.74)
	return out


static func flying(t: float, speed: float, locked: bool, half: float) -> Array:
	var out := [] if locked else dull(t, speed)
	var axis := Vector3.RIGHT if locked else UP
	var r := half * 2.02
	_bow(out, Vector3.ZERO, Vector3.FORWARD, axis, r, t, locked)
	for side: float in [-1.0, 1.0]:
		for i in 8:
			var u := fposmod(i / 8.0 + t * 2.6, 1.0)
			var p := Vector3.BACK * (r * 0.42 + u * 0.69)
			p += axis * side * r * (0.93 if locked else 0.83 - u * 0.69)
			if not locked:
				p += Vector3.RIGHT * side * 0.07 * sin(t * 17.4 + u * 5.8)
			_it(out, p, (1.0 - u) * 0.064, GLASS[2 + i % 2] if locked else COPPER)
	return out


static func _posts(out: Array, p: Vector3, way: Vector3, t: float, high: float, locked: bool) -> void:
	var side := way.cross(UP).normalized()
	var rise := smoothstep(0.0, 0.22, t)
	if locked:
		for i in 4:
			var at := p + UP * (0.26 + i * high * 0.233) * rise
			_bow(out, at, way if i % 2 == 0 else -way, side, 0.27, t + i, true)
	else:
		var tip := p + UP * high * rise
		_spine(out, p, tip, 0.093, GLASS[1])
		_spine(out, p + way * 0.064, tip + way * 0.064, 0.062, PEARL)
		for i in 8:
			var k := (i + 0.5) / 8.0
			var a := p.lerp(tip, k)
			var off := side * (0.072 + absf(sin(t * 4.1 + k * 4.0)) * 0.082)
			_spine(out, a - off, a + off + UP * 0.104, 0.064, COPPER if i % 2 == 0 else GLASS[3])
		_it(out, tip, 0.126, PEARL, 0.83)


static func paint(out: Array, c: Node) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	var locked: bool = c.spec.subject == "blades"
	var tone := GOLD if locked else COPPER
	var axis := side if locked else UP
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		_spine(out, a, b, 0.079, GLASS[1])
		if locked:
			for k: float in [-0.35, 0.35]:
				_hairline(out, a + axis * k * 0.2, b + axis * k, 0.02, 2.3)
			_hairline(out, b - axis * 0.35, b + axis * 0.35, 0.026, 2.6)
		for i in (0 if locked else 4):
			var p := a.lerp(b, fposmod(t * 2.0 + i * 0.25, 1.0))
			_bow(out, p, c.saw.dir, axis, 0.26, t + i, locked)
	for p: Vector3 in c.posts:
		if locked:
			_spine(out, p, p + UP * 0.12, 0.05, GLASS[1])          # (the sheet itself: planes())
		else:
			_posts(out, p, d, t, float(c.cfg.wall_high_m), locked)
	if c.hunt.is_finite():
		if locked and c.spec.form == "raise":
			var rise := smoothstep(0.0, float(c.cfg.hunt_s), t)
			_hairline(out, c.hunt, c.hunt + UP * 2.7 * rise, 0.03, 2.6)
			for k: float in [-0.05, 0.05]:
				_hairline(out, c.hunt - d * k * 3.0, c.hunt - d * k * 3.0 + UP * 2.4 * rise, 0.014, 1.4)
		elif locked:
			var m: Vector3 = c.hunt + UP * float(c.cfg.rise_m) * smoothstep(0.0, float(c.cfg.hunt_s), t)
			_bow(out, m, d, side, 0.41, t, true)
			for k: float in [-1.0, 1.0]:
				_spine(out, c.hunt + UP * 0.06 + side * k * 0.44, m, 0.067, GLASS[2])
		else:
			_posts(out, c.hunt, d, t, float(c.cfg.wall_high_m), false)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.052
		for k: float in [-1.0, 1.0]:
			_bow(out, a - d * k * 0.35, d * k, side, 0.51, t, locked)
			_spine(out, a - d * 0.29 - side * k * 0.22, a + d * 0.29 + side * k * 0.22, 0.06, GLASS[2])
		for i in 5:
			_it(out, a + side * (i - 2) * 0.148, 0.071, tone)
	if c.coat > 0.0 and is_instance_valid(c.source.torso):
		for k: float in [-1.0, 1.0]:
			var p: Vector3 = c.source.torso.global_position + side * k * 0.28 + d * 0.21 + UP * sin(t * 4.2 + k) * 0.067
			_bow(out, p, d, axis, 0.24, t, locked)
	if c.fan.is_finite() and not locked:
		var radius := float(c.spec.radius_m) * clampf(t / float(c.cfg.ring_s), 0.0, 1.0)
		for i in 12:
			var normal := d.rotated(UP, i * TAU / 12.0)
			_bow(out, c.fan + normal * radius, normal, normal.cross(UP) if locked else UP, 0.35, t, locked)
	for q: Dictionary in c.stuck:
		if is_instance_valid(q.b):
			_bow(out, q.b.to_global(q.a), q.b.global_basis * q.d, side, 0.29, t, true)
	for cut: Dictionary in c.cuts:
		var fade := clampf((t - float(cut.born)) / float(c.cfg.line_s), 0.0, 1.0)
		var away: Vector3 = cut.axis.cross(d).normalized()
		for i in range(-13, 14):
			var u := float(i) / 13.0
			var a: Vector3 = cut.at + cut.axis * u * float(cut.half)
			var width := (1.0 - fade) * 0.084
			_it(out, a, width, PEARL if i % 3 else tone, 0.81)
			if not locked:
				var p := a + away * signf(u) * fade * 0.3 - UP * fade * fade * 0.47
				_it(out, p, width * 0.84, COPPER if i % 2 else GLASS[2])


static func fan(out: Array, volley: Dictionary, angle: float, reach: float, span: float, age: float) -> void:
	var d: Vector3 = volley.dir
	for i in range(-3, 4):
		var tilt := d.rotated(UP, i * deg_to_rad(angle) / 3.0)
		var p: Vector3 = volley.from + tilt * reach * clampf(age / span, 0.0, 1.0)
		_bow(out, p, tilt, UP, 0.32, age, false)


static func glow(c: Node) -> Array:
	if not c.cuts.is_empty():
		return [{"at": c.cuts.back().at, "c": GLASS[2], "r": 2.27, "e": 0.64}]
	if c.hunt.is_finite():
		return [{"at": c.hunt + UP, "c": GLASS[3], "r": 2.84, "e": 0.73}]
	return []


static func _hairline(out: Array, a: Vector3, b: Vector3, w: float, shine: float, col := PEARL) -> void:
	var n := clampi(ceili(a.distance_to(b) / (w * 0.95)), 1, 170)
	for i in n + 1:
		out.append(VoxelShape.cube(a.lerp(b, float(i) / n), w, col, shine, 0.0))


## Pure Edge: the plane itself, a hair of light as wide as a door, with two finer ones behind it. No wobble.
static func planes(out: Array, c: Node) -> void:
	var half := float(c.cfg.plane_m) * 0.5 * (0.6 if c.spec.form == "burst" else 1.0)
	for p: SolidPieces.Piece in c.thrown:
		if not p.in_flight() or not p.has_meta(&"plane") or p.has_meta(&"unbound") or p.has_meta(&"blunted"):
			continue
		var q: Dictionary = p.get_meta(&"plane")
		for i in 3:
			var at: Vector3 = p.pos - (q.way as Vector3) * i * 0.22
			if (at - (q.from as Vector3)).dot(q.way) > 0.0:
				_hairline(out, at - (q.axis as Vector3) * half * (1.0 - i * 0.08), at + (q.axis as Vector3) * half * (1.0 - i * 0.08), 0.022 - i * 0.005, 2.6 - i * 0.9)
	if c.posts.size() > 1:
		var high := UP * float(c.cfg.chest_m)
		var a: Vector3 = c.posts[0] + high
		var b: Vector3 = c.posts[c.posts.size() - 1] + high
		var d: Vector3 = c.flat_aim()
		for k: float in [-0.35, 0.35]:
			_hairline(out, a + d * k, b + d * k, 0.03, 2.4)
		for e: Vector3 in [a, b]:
			_hairline(out, e - d * 0.35, e + d * 0.35, 0.03, 2.4)
		var u := fposmod(float(c.age) * 0.6, 1.0)
		_hairline(out, a.lerp(b, u) - d * 0.35, a.lerp(b, u) + d * 0.35, 0.018, 1.7)
	if c.fan.is_finite():
		var r := float(c.cfg.nova_m) * clampf(float(c.age) / float(c.cfg.ring_s), 0.0, 1.0)
		var n := clampi(ceili(TAU * r / 0.03), 8, 420)
		for i in n:
			var u := Vector3(sin(i * TAU / n), 0.0, cos(i * TAU / n))
			out.append(VoxelShape.cube(c.fan + u * r, 0.028, PEARL, 2.5, 0.0))
	if not c.sheet.is_empty() and float(c.age) < float(c.sheet.end):
		var s: Dictionary = c.sheet
		var u := clampf((float(c.age) - float(s.born)) / 0.14, 0.0, 1.0)
		for k: float in [-1.0, 1.0]:
			_hairline(out, s.at + s.side * k * s.half - s.way * 0.3, s.at + s.side * k * s.half + s.way * 2.0 * u, 0.026, 2.2)
		_hairline(out, s.at - s.side * s.half + s.way * 2.0 * u, s.at + s.side * s.half + s.way * 2.0 * u, 0.028, 2.5)
	for e: Dictionary in c._halved:
		var t := float(c.age) - float(e.born)
		for k: float in [-1.0, 1.0]:
			var m: Vector3 = e.at + e.side * k * (0.05 + t * 0.9)
			for i in 10:
				var g := float(i) * 2.39996
				var z := 1.0 - 2.0 * (i + 0.5) / 10.0
				var v := Vector3(sqrt(1.0 - z * z) * cos(g), z, sqrt(1.0 - z * z) * sin(g)) * float(e.r)
				v += e.side * k * maxf(0.0, -v.dot(e.side) * k)
				_it(out, m + v, float(e.r) * 0.75, Color("7d766c") if i % 3 else Color("a49b8c"), 0.0)
			_it(out, m, float(e.r) * 1.1, Color("d9d2c4"), 0.05)
