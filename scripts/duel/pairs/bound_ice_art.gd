extends RefCounted
## Indigo cores sit between three white rails. Clear ice is negative
## space between bevels, with straight caustics moving over the facets.
const UP := Vector3.UP
const WHITE := Color("fffefb")
const FROST := Color("c3fffc")
const BLUE := Color("38c5fb")
const AZURE := Color("1470c9")
const INK := Color("243986")
const LILAC := Color("abafff")
const WARM := Color("ffe291")
const COLD := [AZURE, BLUE, INK, FROST]
const CLEAR := [FROST, WHITE, LILAC, BLUE]


static func pay(spikes: bool) -> Dictionary:
	return {"kind": "plaster", "colors": COLD if spikes else CLEAR, "cold": [INK, BLUE] if spikes else [BLUE, LILAC],
		"fill": 0.098, "size": 0.055, "top": 0.93, "climb_s": 0.14, "burn_s": 0.27, "linger_s": 0.54, "emit": 0.48}


static func _dash(out: Array, a: Vector3, b: Vector3, w: float, col: Color, lit := 0.42) -> void:
	var n := clampi(ceili(a.distance_to(b) / w), 1, 34)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), w, col, lit, 1.0, 0.82))


static func _star(out: Array, at: Vector3, r: float) -> void:
	for v: Vector3 in [UP, -UP, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		out.append(VoxelShape.cube(at + v * r * 0.53, r * 0.34, FROST, 1.32))
		out.append(VoxelShape.cube(at + v * r * 0.91, r * 0.17, WHITE, 1.78))
	out.append(VoxelShape.cube(at, r * 0.81, WHITE, 1.85))


static func _nail(out: Array, a: Vector3, b: Vector3, w: float, t: float) -> void:
	var axis := a.direction_to(b)
	if axis.is_zero_approx():
		return
	var side := Vector3.RIGHT if absf(axis.y) > 0.98 else axis.cross(UP).normalized()
	var n := clampi(ceili(a.distance_to(b) / (w * 0.71)), 5, 22)
	for i in n:
		var u := i / float(n)
		var at := a.lerp(b, u)
		var r := w * (0.97 - 0.78 * u * u)
		out.append(VoxelShape.cube(at, r * 1.14, AZURE if i % 3 else INK, 0.26, 1.0, 0.91))
		for j in 3:
			var v := side.rotated(axis, j * TAU / 3.0)
			var c := WHITE if j == 0 or posmod(i - floori(t * 9.0), n) == 0 else (FROST if j == 1 else BLUE)
			out.append(VoxelShape.cube(at + v * r * 0.64, r * 0.53, c, 0.83, 1.0, 0.9))
	out.append(VoxelShape.cube(b, w * 0.28, WHITE, 1.43))


static func _orb(out: Array, at: Vector3, r: float, t: float) -> void:
	out.append(VoxelShape.cube(at, r * 1.18, WHITE, 1.18))
	for ring in range(-2, 3):
		var mult := sqrt(1.0 - 0.16 * ring * ring)
		var n := 10 if ring == 0 else 8
		for j in n:
			var a := TAU * j / n + t + ring * 0.36
			var v := Vector3(cos(a) * mult, ring * 0.4, sin(a) * mult)
			var c := FROST if ring > 0 else (BLUE if j % 3 else LILAC)
			out.append(VoxelShape.cube(at + v * r * 0.91, r * 0.51, c, 0.61, 1.0, 0.92))


static func flight(t: float, _speed: float, spikes: bool, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	if spikes:
		_nail(out, Vector3.BACK * 0.63, Vector3.FORWARD * 0.39, 0.252, t)
		for i in 3:
			var arm := Vector3.UP.rotated(Vector3.BACK, i * TAU / 3.0)
			_dash(out, Vector3.BACK * 0.56 + arm * 0.14, Vector3.BACK * 1.13 + arm * 0.29, 0.064, BLUE)
	else:
		_orb(out, Vector3.ZERO, 0.242, t * 3.2)
		for i in 7:
			var trail := Vector3.UP.rotated(Vector3.BACK, t * 4.1 + 0.89 * i)
			out.append(VoxelShape.cube(trail * 0.19 + Vector3.BACK * (0.21 + 0.1 * i), 0.113 - 0.011 * i, CLEAR[i % 4], 0.71))
	return out


static func _pikes(out: Array, at: Vector3, side: Vector3, face: Vector3, h: float, t: float, high: bool) -> void:
	# A raised stake has a broad buried root, and straight radial barbs.
	for i in range(-1, 2):
		var a := at + side * i * 0.23
		for j in 3:
			out.append(VoxelShape.cube(a + UP * h * (0.07 + j * 0.126), 0.256, COLD[(i + j + 1) % 3], 0.29, 1.0, 0.91))
		var b := a + side * i * 0.103 + UP * h * (1.13 if i == 0 else 0.68) + face * 0.14
		_nail(out, a + UP * h * 0.24, b, 0.194 if i == 0 else 0.156, t + i)
		if i == 0:
			_star(out, b, 0.102)
	for k in (8 if high else 2):
		var d := face.rotated(UP, TAU * k / (8 if high else 2))
		_nail(out, at + UP * h * 0.43, at + UP * h * 0.61 + d * (0.91 if high else 0.45), 0.128, t)


static func _window(out: Array, at: Vector3, side: Vector3, face: Vector3, h: float, t: float, plain: bool, half: float) -> void:
	var edge := AZURE if plain else WHITE
	var mid := at + UP * h * 0.51
	for i in [-1, 1]:
		var rim := at + side * half * float(i)
		_dash(out, rim, rim + UP * h, 0.097, BLUE)
		_dash(out, rim - face * 0.129, rim - face * 0.129 + UP * h, 0.058, edge, 0.87)
		var cap := mid + UP * h * float(i) * 0.45
		_dash(out, cap - side * half, cap + side * half, 0.123, FROST)
		for j in [-1, 1]:
			var tip := mid + side * half * 0.89 * float(j)
			_dash(out, tip, cap, 0.069, LILAC if j == 1 else BLUE)
			_dash(out, tip + face * float(i) * 0.035, cap + face * float(i) * 0.097, 0.043, edge)
	if not plain:
		var v := fposmod(t * 0.44, 1.0)
		_star(out, mid + UP * (0.25 - absf(v - 0.5)) * h, 0.095)
	else:
		_dash(out, mid, mid + side * 0.23 + UP * 0.16, 0.069, INK)
		_dash(out, mid, mid - side * 0.07 - UP * 0.26, 0.069, INK)


static func _plate(out: Array, at: Vector3, aim: Vector3, spikes: bool, armed: bool, t: float) -> void:
	# A sprung harpoon sits between chisel marks. The other order
	# leaves two open, faceted jaws pointing at the approaching knee.
	for i in (3 if spikes else 2):
		var d := aim.rotated(UP, TAU * i / (3 if spikes else 2))
		var side := d.cross(UP)
		var root := at + d * 0.53 + UP * 0.047
		var light := WHITE if armed else AZURE
		for k: int in [-1, 1]:
			var tip := at + d * 0.171 + side * k * 0.229 + UP * 0.054
			_dash(out, root, tip, 0.064, light)
			_dash(out, tip, tip + d * 0.17, 0.074, BLUE)
		if spikes:
			_nail(out, root, at + UP * (0.21 + 0.031 * sin(t * 3.1)), 0.116, t)
		else:
			_window(out, root, side, d, 0.41, t, false, 0.28)


static func _cuff(out: Array, m: Dictionary, t: float) -> void:
	if not is_instance_valid(m.p):
		return
	var p: VoxelPart = m.p
	var tr := p.global_transform.orthonormalized()
	var half := p.half_ext.min(Vector3(0.44, 0.49, 0.42)) + Vector3.ONE * 0.053
	var edge := AZURE if m.plain else (WARM if m.armour else WHITE)
	for j in 6:
		var a := TAU * j / 6.0
		var x := Vector3(half.x * cos(a), 0, half.z * sin(a)) * 1.19
		var y := Vector3(half.x * cos(a + TAU / 6), 0, half.z * sin(a + TAU / 6)) * 1.19
		_dash(out, tr * (x - UP * half.y), tr * (x + UP * half.y), 0.047, edge, 0.85)
		for s: int in [-1, 1]:
			var tip := UP * half.y * s
			_dash(out, tr * (x + tip), tr * (y + tip), 0.073, BLUE if s == -1 else FROST)
		if not m.plain:
			var u := fposmod(t + j * 0.211, 1.0)
			out.append(VoxelShape.cube(tr * (x.lerp(y, u) + UP * half.y * (u * 2.0 - 1.0)), 0.058, edge, 1.39))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if calm else float(c.age)
	var face: Vector3 = c.flat_aim()
	var side := face.cross(UP)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var strips := clampi(ceili(a.distance_to(b) / 0.81), 1, 21)
		for i in strips:
			var ahead := a.lerp(b, float(i + 1) / strips)
			var behind := a.lerp(b, float(i) / strips)
			if c.spikes:
				_nail(out, behind, ahead, 0.115, t)
			else:
				_dash(out, behind, ahead, 0.091, WHITE, 0.93)
				_dash(out, behind + side * 0.079, ahead + side * 0.079, 0.051, BLUE)
				out.append(VoxelShape.cube(behind.lerp(ahead, fposmod(t * 2.3, 1.0)), 0.161, FROST, 0.57))
	if not c.front.is_empty():
		for i in 14:
			var axis := face.rotated(UP, TAU * i / 14.0)
			var tip: Vector3 = c.front.at + axis * float(c.front.r) + UP * 0.18 * sin(i * 2.45)
			if c.spikes:
				_nail(out, tip - axis * 0.75, tip, 0.163, t)
			else:
				_orb(out, tip, 0.138, t)
	if not c.trap.is_empty():
		_plate(out, c.trap.at, face, c.spikes, c.age >= c.trap.arm, t)
	var high: bool = c.spec.form == "raise"
	var grow := float(c.cfg.rise_s if high else c.cfg.arm_s)
	var h := float(c.cfg.post_h) * (0.19 + 0.81 * smoothstep(0.0, grow, float(c.age)))
	for post: Dictionary in c.posts:
		if high and not post.plain:
			for j in 12:
				var d := face.rotated(UP, TAU * j / 12.0)
				var edge: Vector3 = post.at + UP * 0.046 + d * float(c.cfg.rise_m)
				var inner: Vector3 = post.at + UP * 0.046 + d * 0.34
				for i in 7:
					var step := (i + 0.41) / 7.0
					var col := WHITE if posmod(i - floori(t * 6.0), 7) == 0 else BLUE
					out.append(VoxelShape.cube(inner.lerp(edge, step), 0.074 + 0.019 * step, col, 0.62))
				if c.spikes:
					_nail(out, edge - d * 0.31, edge + UP * 0.23, 0.086, t)
				else:
					_dash(out, edge - d * 0.11, edge + UP * 0.139, 0.069, WHITE)
		if c.spikes:
			_pikes(out, post.at, side, face, h, t, high)
		else:
			_window(out, post.at, side, face, h, t, post.plain, float(c.cfg.post_w) * 0.445)
			if high:
				_window(out, post.at, face, side, h, t, post.plain, 0.176)
	for m: Dictionary in c.marks.values():
		if c.spikes:
			for link: Dictionary in m.links:
				var root: Vector3 = link.at - link.dir * 0.33
				_nail(out, root, link.anchor, 0.132, t)
				_star(out, link.anchor, 0.118)
				if m.tension > 0.0:
					_dash(out, root, link.at, 0.066, WARM, 1.01)
		else:
			_cuff(out, m, t)
	if c.spikes and c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 8:
			var d := face.rotated(UP, TAU * i / 8.0)
			var p: Vector3 = c.source.torso.global_position + UP * sin(i * 3.1) * 0.15
			_nail(out, p + d * 0.196, p + d * 0.396 + UP * 0.21, 0.102, t)
