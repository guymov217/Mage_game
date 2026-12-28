extends RefCounted
## A white pearl flattens into a curling breaker. Foam combs peel away
## from the rolled lip, leaving short dark comb marks on the trail.
const FLOW := [Color("153980"), Color("185cbc"), Color("208ddd"), Color("3dbee9")]
const SALT := [Color("a0f4fb"), Color("effdf9"), Color("7cd4fe")]
const UP := Vector3.UP


static func _cube(out: Array, at: Vector3, size: float, tint: Color, shine := 0.17) -> void:
	if size > 0.008:
		out.append(VoxelShape.cube(at, size, tint, shine, 0.93, 0.83))


static func _bubble(out: Array, q: Vector3, r: float, t: float) -> void:
	for i in 32:
		var y := 1.0 - 2.0 * i / 31.0
		var d := Vector3.FORWARD.rotated(UP, i * 2.39996 + t * 5.1) * sqrt(maxf(0.0, 1.0 - y * y))
		_cube(out, q + (d + UP * y) * r, r * 0.49, FLOW[3] if i % 3 else SALT[0], 0.34)
	_cube(out, q, r * 1.27, SALT[1], 0.77)


static func _breaker(out: Array, q: Vector3, d: Vector3, wide: float, h: float, t: float) -> void:
	var edge := d.cross(UP)
	var n := maxi(6, ceili(wide * 16.0))
	for j in n + 1:
		var u := float(j) / n * 2.0 - 1.0
		var x := q + edge * u * wide
		var bend := u * u
		var a := 0.5 + 0.5 * sin(t * 12.0 + u * 7.0)
		var top := h * (0.9 + a * 0.21 - bend * 0.38)
		x -= d * bend * 0.19
		for k in 5:
			var rise := k / 4.0
			var v := x + UP * (top * rise + 0.052) - d * (0.51 - rise * rise * 0.54)
			_cube(out, v, 0.166, FLOW[mini(k, 3)], 0.14 + 0.11 * rise)
		var lip := x + UP * top + d * 0.081
		_cube(out, lip, 0.148, SALT[1] if j % 3 else SALT[0], 0.54)
		_cube(out, lip + d * 0.096 - UP * 0.11, 0.123, FLOW[3], 0.28)
		if j % 2 == 0:
			var scatter := fposmod(t * 4.4 + j * 0.387, 1.0)
			_cube(out, lip + UP * sin(scatter * PI) * 0.18 - d * scatter * 0.57, (1.0 - scatter) * 0.104, SALT[0], 0.46)


static func _weir(out: Array, c: Node, t: float, side: Vector3, d: Vector3) -> void:
	var h := float(c.cfg.post_h) * smoothstep(0.0, 0.24, t)
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		var angle: float = i * 0.84 + t * 5.1
		var top := h * (0.76 + 0.16 * cos(angle) + 0.06 * sin(t * 6.3 + i))
		for j in 13:
			var u := (j + fposmod(-t * 8.2 + i * 0.24, 1.0)) / 13.0
			var pour := (1.0 - u) * (1.0 - u)
			var x := a + UP * (u * top + 0.066)
			x += side * sin(u * 6.29 + angle) * 0.048
			_cube(out, x, 0.157, FLOW[1], 0.11)
			for s: float in [-1.0, 1.0]:
				var lip := x + d * s * (0.075 + pour * 0.28) + side * s * 0.086
				_cube(out, lip, 0.132, FLOW[3] if j % 3 else SALT[2], 0.29)
				if j == 0:
					_cube(out, lip + d * 0.095 * s, 0.155, SALT[1], 0.41)
		_bubble(out, a + UP * top, 0.11, angle)


static func _basin(out: Array, at: Vector3, t: float, flat: Vector3, open: float) -> void:
	for j in 24:
		var d := flat.rotated(UP, TAU * j / 24.0)
		for i in 6:
			var f := i / 5.0
			var q := at + d * (0.124 + 0.46 * sqrt(f)) + UP * (0.068 + f * f * open * 0.62)
			_cube(out, q, 0.149, FLOW[2] if i < 5 else SALT[0], 0.36)
		if j % 4 == 0:
			for h in 4:
				_cube(out, at + d * 0.34 + UP * h * 0.12, 0.159, FLOW[0], 0.16)
	_bubble(out, at + UP * open * (0.76 + sin(t * 5.3) * 0.08), 0.232, t)


static func paint(out: Array, c: Node) -> void:
	var flat: Vector3 = c.flat_aim()
	var edge := flat.cross(UP)
	var t: float = c.age
	if c.basin.is_finite():
		_basin(out, c.basin, t, flat, smoothstep(0.0, float(c.cfg.basin_s), t))
	_weir(out, c, t, edge, flat)
	for q: Dictionary in c.waves:
		if c.spec.form == "bolt" and float(q.age) < float(c.cfg.mouth_s):
			var from: Vector3 = c.ev.tip
			var u := smoothstep(0.0, float(c.cfg.mouth_s), float(q.age))
			_bubble(out, from.lerp(q.pos + UP * 0.22, u), 0.19 + 0.09 * u, t)
		else:
			_breaker(out, q.pos, q.dir, float(q.wide), float(c.cfg.crest_m), t)
	for x: Dictionary in c.wake:
		var left := 1.0 - clampf((t - float(x.born)) / float(c.cfg.wet_s), 0.0, 1.0)
		for i in range(-3, 4):
			var q: Vector3 = x.at + edge * 0.17 * i + flat * sin(float(x.born) * 11.3 + i) * 0.18
			_cube(out, q - UP * 0.045 * left, left * 0.146, FLOW[1] if i % 3 else FLOW[3], 0.16)
	if not c.trap.is_empty():
		var r := float(c.trap.r)
		for i in range(-4, 5):
			for j in 10:
				var u := j / 9.0
				var v := r * (u * 0.94 - absf(i) * 0.12 - 0.18)
				var q: Vector3 = c.trap.at + edge * i * r * 0.164 + flat * v
				_cube(out, q + UP * (0.03 + 0.046 * u), r * 0.134, SALT[0] if j >= 8 else FLOW[1 + posmod(j - int(t * 7.0), 3)], 0.28)
	if c.coat > 0.0:
		for i in 7:
			var d := flat.rotated(UP, TAU * i / 7.0 + t * 2.07)
			var torso: Vector3 = c.source.torso.global_position
			for j in 8:
				var u := fposmod(t * 1.24 + j * 0.125, 1.0)
				var q := torso + d.rotated(UP, u) * (0.33 + u * u * 0.128) + UP * (0.25 - u * 0.94)
				_cube(out, q, 0.105, SALT[0] if j % 3 == 0 else FLOW[3], 0.34)


static func glow(c: Node) -> Array:
	if not c.posts.is_empty():
		return [{"at": c.posts[c.posts.size() >> 1] + UP, "c": FLOW[2], "r": 3.71, "e": 0.84}]
	if c.basin.is_finite():
		return [{"at": c.basin + UP * 0.6, "c": SALT[0], "r": 2.26, "e": 0.79}]
	if not c.waves.is_empty():
		return [{"at": c.waves.front().pos + UP * 0.53, "c": FLOW[3], "r": 2.2, "e": 0.73}]
	return []
