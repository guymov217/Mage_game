extends RefCounted
## Square faces and stepped ridges close round a white core. In reverse
## order the fingers separate to reveal a glowing, empty palm.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const WHITE := Color("fffef3")
const LILAC := Color("e2d6ff")
const VIOLET := Color("9c52f4")
const INK := Color("48257e")
const CYAN := Color("85dafa")
const GOLD := Color("f9c474")
const BLUE := [VIOLET, LILAC, INK, WHITE]


static func pay(cube: bool) -> Dictionary:
	return {"kind": "plaster", "colors": BLUE if cube else [WHITE, CYAN, LILAC], "cold": [INK, VIOLET] if cube else [VIOLET, LILAC],
		"fill": 0.102, "size": 0.057, "top": 0.88, "climb_s": 0.15, "burn_s": 0.33, "linger_s": 0.54, "emit": 0.53}


static func edge(out: Array, a: Vector3, b: Vector3, w: float, col: Color, lit := 0.5) -> void:
	var n := clampi(ceili(a.distance_to(b) / w), 1, 32)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, (i + 0.5) / n), w, col, lit))


static func block(out: Array, at: Vector3, frame: Basis, w: float, t: float, cracked: bool) -> void:
	# A playable top, four dark corner teeth and one white inlay on
	# each of the vertical faces. A diagonal fault warns of expiry.
	out.append(VoxelShape.cube(at, w * 0.68, WHITE, 0.93))
	for x in range(-1, 2):
		for z in range(-1, 2):
			var upright := frame * Vector3(x, 0, z) * w * 0.333
			var col := VIOLET if x * z != 0 else LILAC
			out.append(VoxelShape.cube(at + upright + UP * w * 0.335, w * 0.335, col if x != 0 or z != 0 else WHITE, 0.43))
			out.append(VoxelShape.cube(at + upright - UP * w * 0.335, w * 0.335, INK if x * z else VIOLET, 0.34))
			if x * z != 0:
				out.append(VoxelShape.cube(at + upright, w * 0.335, INK, 0.28))
	for i in 4:
		var axis := frame * Vector3.FORWARD.rotated(UP, i * PI * 0.5)
		var tangent := axis.cross(UP)
		var mid := at + axis * w * 0.456
		var p := mid + tangent * w * 0.29
		var q := mid - tangent * w * 0.29
		for s: int in [-1, 1]:
			var tip := mid + UP * w * 0.23 * s
			edge(out, p, tip, w * 0.086, LILAC)
			edge(out, q, tip, w * 0.086, WHITE, 0.69)
		var glint := fposmod(t * 0.41 + 0.23 * i, 1.0)
		out.append(VoxelShape.cube(mid + tangent * w * (glint - 0.5) * 0.34, w * 0.128, WHITE, 1.37))
		if cracked:
			edge(out, mid - UP * 0.21, mid + tangent * 0.091, 0.061, GOLD, 0.93)
			edge(out, mid + tangent * 0.091, mid + UP * 0.22 - tangent * 0.062, 0.053, GOLD, 0.92)


static func palm(out: Array, at: Vector3, facing: Vector3, width: float, curled: float) -> void:
	var axis := facing.normalized() if not facing.is_zero_approx() else Vector3.FORWARD
	var x := axis.cross(UP).normalized() if absf(axis.y) < 0.97 else Vector3.RIGHT
	var y := x.cross(axis)
	var tr := Transform3D(Basis(x, axis, -y), at)
	Hand.far_cubes(out, tr, width, curled, 0.93)
	for i in 4:
		var p := at + x * width * ((i - 1.5) * 0.196) + y * width * 0.31 + axis * 0.081
		var tip := p + (y + x * (i - 1.5) * 0.28) * width * (0.46 + (0.14 if i in [1, 2] else 0.0))
		edge(out, p, tip, width * 0.074, WHITE, 0.81)
		out.append(VoxelShape.cube(tip, width * 0.117, LILAC, 1.05))
	out.append(VoxelShape.cube(at + axis * width * 0.15, width * 0.18, WHITE, 1.05))


static func _seed(out: Array, at: Vector3, width: float, t: float) -> void:
	out.append(VoxelShape.cube(at, width, WHITE, 1.13))
	for j in 3:
		var plane := Basis(Vector3.RIGHT, PI * j / 3.0 + t)
		for i in 10:
			var a := TAU * i / 10.0 + j
			var point := at + plane * Vector3(cos(a), 0, sin(a)) * width * 0.67
			out.append(VoxelShape.cube(point, width * 0.314, WHITE if j == 2 else LILAC, 0.92))


static func flight(t: float, _speed: float, cube: bool, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	if cube:
		block(out, Vector3.ZERO, Basis.IDENTITY, 0.41, t, false)
		Hand.far_cubes(out, Transform3D(Basis.IDENTITY, UP * 0.246 + Vector3.BACK * 0.125), 0.53, 0.83)
	else:
		_seed(out, Vector3.ZERO, 0.303, t)
		for j in 5:
			var x := (j - 2) * 0.076
			var a := Vector3(x, 0.13 - x * x * 3.41, 0.13)
			edge(out, a, a + Vector3(x * 1.71, x, 0.36), 0.061, VIOLET, 0.52)
	return out


static func cradle(out: Array, at: Vector3, t: float) -> void:
	for i in 4:
		var d := Vector3.FORWARD.rotated(UP, PI * i * 0.5)
		var base := at + d * 0.24 + UP * 0.03
		edge(out, base, base + d * 0.09 + UP * (0.131 + sin(t * 3.4) * 0.032), 0.05, GOLD, 0.74)
		out.append(VoxelShape.cube(base, 0.071, WHITE, 1.05))


static func _rune(out: Array, at: Vector3, d: Vector3, cube: bool, t: float) -> void:
	if cube:
		for i in 4:
			var axis := d.rotated(UP, PI * 0.5 * i)
			var side := axis.cross(UP)
			var corner := at + (axis + side) * 0.315 + UP * 0.065
			edge(out, corner, corner - axis * 0.19, 0.071, LILAC)
			edge(out, corner, corner - side * 0.19, 0.071, VIOLET)
			edge(out, corner, corner + UP * 0.184, 0.074, WHITE, 0.83)
		block(out, at + UP * (0.189 + 0.052 * sin(t * 3.1)), Basis.looking_at(d, UP), 0.247, t, false)
	else:
		palm(out, at + UP * 0.117, UP, 0.6, 0.087)
		cradle(out, at, t)


static func paint(c: Node, out: Array, t: float) -> void:
	var d: Vector3 = c.flat_aim()
	var frame := Basis.looking_at(d, UP)
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var count := clampi(ceili(a.distance_to(b) / 0.6), 1, 26)
		for i in count:
			var start := a.lerp(b, float(i) / count)
			var end := a.lerp(b, float(i + 1) / count)
			edge(out, start, end, 0.073, VIOLET if c.cubes else WHITE, 0.73)
			if i % 2 == 0:
				var mid := start.lerp(end, fposmod(t * 2.29, 1.0))
				out.append(VoxelShape.cube(mid, 0.134, WHITE if c.cubes else LILAC, 0.91))
	if not c.trap.is_empty():
		_rune(out, c.trap.at, d, c.cubes, t)
	for q: Dictionary in c.sites:
		var u := clampf(float(c.age) / maxf(0.01, float(q.ready)), 0.0, 1.0)
		var high: bool = c.spec.form == "raise"
		var mid: Vector3 = q.at + UP * 1.08
		if c.cubes:
			block(out, mid, frame, float(c.cfg.side_m) * (0.27 + u * 0.73), t, false)
			if high:
				Hand.far_cubes(out, Hand.facing(mid - UP * 0.42, UP), 0.86, 0.23)
		else:
			var h := 1.86 * (0.23 + u * 0.77)
			var at: Vector3 = q.at
			var base := at + UP * 0.12
			var neck := at + UP * h * 0.48
			for sign_: int in [-1, 1]:
				var branch := d.cross(UP) * 0.27 * sign_
				edge(out, base + branch, neck, 0.099, LILAC)
				edge(out, base + branch, at + branch + UP * 0.39, 0.083, VIOLET)
			palm(out, neck, -d, 0.67, 0.15 + 0.11 * sin(t * 2.3))
			if high:
				edge(out, base, at + UP * h * 1.31, 0.18, WHITE)
				_seed(out, at + UP * h * 1.31, 0.34, t)
				for i in 10:
					var way := d.rotated(UP, TAU * i / 10.0)
					var tip := base + way * float(c.cfg.rise_m)
					edge(out, tip, tip - way * 0.18 + UP * 0.16, 0.069, WHITE)
	if c.spec.form == "nova" and c.age < 0.32 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 4:
			var way := d.rotated(UP, PI * 0.5 * i)
			var at: Vector3 = c.source.torso.global_position + way * float(c.cfg.nova_m) * minf(1.0, c.age / 0.32)
			palm(out, at, way, 0.38, 0.77 if c.cubes else 0.1)
	for q: Dictionary in c.prints:
		var u := clampf((float(c.age) - float(q.t)) / 0.36, 0.0, 1.0)
		if c.cubes:
			Hand.far_cubes(out, Hand.facing(q.at, q.dir), 0.62, 0.81 - u * 0.41)
		else:
			palm(out, q.at - q.dir * 0.22, -q.dir, 0.38 + 0.31 * u, 0.7 - u * 0.68)
