extends RefCounted
## A glass-red reservoir with a travelling meniscus. Its gold orbit
## shows the remaining spending window. The reverse order twists a
## pair of opposing fingers, or a mint silk knot, around one actual cut.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Ink := preload("res://scripts/duel/pairs/cautery_art.gd")
const MID := Color("b01740")
const HEART := Color("600e31")
const PINK := Color("ff4f76")
const GOLD := Color("ffb95c")
const LILAC := Color("c182ff")
const MINT := Color("7de9c7")
const RED := [HEART, MID, PINK, Color("e31c41")]
const UP := Vector3.UP


static func mark(wet: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[PINK, MID, Hand.MAIN] if wet else [Hand.DEEP, LILAC, MID],
		"cold":[HEART, Hand.DARK], "size":0.058, "fill":0.15, "climb_s":0.11, "burn_s":0.2, "linger_s":0.39, "emit":0.54, "top":0.74}


static func hand(t: float, _speed: float) -> Array:
	var out := []
	Hand.far_cubes(out, Transform3D.IDENTITY, 0.58, 0.79 + 0.16 * sin(t * 4.5))
	for j in 5:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, 2.39 * j)
		for i in 6:
			var p := d * (0.21 - 0.023 * i) + Vector3.BACK * (0.24 + i * 0.103)
			out.append(VoxelShape.cube(p, 0.091 - 0.009 * i, PINK if i == 3 else MID, 0.38))
	return out


static func drop(t: float, _speed: float) -> Array:
	var out := []
	for j in 6:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, j * TAU / 6.0 + t * 2.1)
		for i in 9:
			var u := float(i) / 9.0
			var p := d * (0.12 + 0.073 * sin(u * TAU)) + Vector3.BACK * (u * 0.92 - 0.22)
			out.append(VoxelShape.cube(p, 0.133 - 0.08 * u, PINK if j == 1 else MID, 0.25, 1.0, 0.99))
	return out


static func dart(t: float, speed: float) -> Array:
	var out := drop(t, speed)
	for j in 2:
		var side := Vector3.RIGHT * (1.0 if j == 0 else -1.0)
		for i in 10:
			var u := i / 9.0
			var arm := side * (0.37 - 0.28 * u) + Vector3.BACK * (0.53 - u)
			out.append(VoxelShape.cube(arm, 0.091, LILAC if i >= 7 else Hand.DEEP, 0.58))
	return out


static func _thread(out: Array, a: Vector3, b: Vector3, t: float, bright: Color, rise := 0.45) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.11), 9, 113)
	for i in n:
		var u := (float(i) + fposmod(t * 4.1, 1.0)) / float(n)
		var p := a.lerp(b, u) + UP * rise * sin(u * PI)
		var w := 0.058 + 0.013 * sin(28.0 * u - t)
		out.append(VoxelShape.cube(p, w, MID if i % 5 else bright, 0.51, 1.0, 0.81))
	for j in 3:
		var u := fposmod(t * 0.19 + j / 3.0, 1.0)
		var p := a.lerp(b, u) + UP * rise * sin(u * PI)
		out.append(VoxelShape.cube(p, 0.116, bright, 0.84))


static func _orb(c: Node, out: Array, a: Vector3, t: float) -> void:
	var k := clampf(float(c.stored) / Tuning.f("combo.tk_blood.store_max"), 0.0, 1.0)
	var r := 0.157 + 0.16 * sqrt(k)
	var shade := PINK.lerp(HEART, k)
	var wobble := 0.015 * sin(t * 2.3)
	for y in range(-3, 4):
		var h := y / 3.5
		var rad := sqrt(1.0 - h * h) * r
		for j in 16:
			var d := Vector3.RIGHT.rotated(UP, TAU * j / 16.0 + t * 0.32)
			var bright := h < -0.45 + k * 1.4 + wobble
			var p := a + UP * h * r + d * (rad + wobble)
			var col := PINK if j == 5 and y > 0 else (shade if bright else Hand.DEEP)
			out.append(VoxelShape.cube(p, r * 0.405, col, 0.48 if bright else 0.14, 1.0, 1.0))
	var left := clampf((float(c.expires) - float(c.age)) / Tuning.f("combo.tk_blood.store_s"), 0.0, 1.0)
	for i in ceili(24.0 * left):
		var d := Vector3.RIGHT.rotated(UP, TAU * i / 24.0 + t * 0.37).rotated(Vector3.BACK, 0.57)
		out.append(VoxelShape.cube(a + d * (r + 0.114), 0.055, GOLD if i % 3 == 0 else LILAC, 0.92))
	if c.bowl.is_finite():
		for j in 2:
			var d := Vector3.RIGHT.rotated(UP, j * PI + 0.28 * t)
			Hand.far_cubes(out, Hand.facing(a + d * (r + 0.31) - UP * 0.17, -d), 0.61, 0.69, 0.97, bool(j))


static func _pair(out: Array, a: Vector3, dir: Vector3, k: float, t: float, helping: bool) -> void:
	var axis := dir.normalized() if not dir.is_zero_approx() else Vector3.FORWARD
	var curl := clampf(k * 0.86 + 0.071 * sin(t * 2.2), 0.0, 1.0)
	var side := axis.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	for j in 2:
		var d := side.rotated(axis, 0.51 * sin(t) + PI * j)
		var p := a + d * (0.38 - curl * 0.145) + UP * 0.044
		Hand.far_cubes(out, Hand.facing(p, -d), 0.47, curl, 1.0, bool(j))
		for i in 9:
			var u := i / 8.0
			var q := a + d.rotated(axis, u * PI) * (0.193 + 0.075 * sin(u * PI)) + axis * u * 0.18
			out.append(VoxelShape.cube(q, 0.084, MINT if helping else PINK, 0.71))
	if helping:
		for i in range(-2, 3):
			out.append(VoxelShape.cube(a + UP * 0.41 + side * i * 0.075, 0.079, MINT, 0.82))
			if i != 0:
				out.append(VoxelShape.cube(a + UP * (0.41 + i * 0.075), 0.079, MINT, 0.82))


static func _field(c: Node, out: Array, t: float, reverse: bool) -> void:
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	var arm := clampf(float(c.age) / float(c.cfg.arm_s), 0.11, 1.0)
	var last := Vector3.INF
	for q: Dictionary in c.line:
		var base: Vector3 = q.at + UP * 0.075
		if q.post:
			for j in 4:
				var d := side.rotated(UP, PI * j * 0.5 + t * 0.12)
				var p := base + d * 0.65 + UP * arm * (0.82 + 0.19 * sin(t + j))
				Ink.line(out, base + d * 1.77, base + d * 0.18, 0.118, HEART)
				Ink.line(out, base + d * 0.65, p, 0.087, MID, 0.47)
				Hand.far_cubes(out, Hand.facing(p, -d), 0.5, arm, 0.85)
			continue
		if reverse:
			# A pair of closing hands twists a crimson ribbon between
			# them. Leave the gaps open so one can see approaching feet.
			var beat := sin(t * 0.82 + base.dot(side) * 1.65)
			var tight := 0.5 + 0.5 * beat
			var waist := base + UP * arm * (0.85 + 0.13 * beat)
			var top := base + UP * arm * (1.95 - 0.3 * tight)
			var width := 0.29 - 0.14 * tight
			for sign_: float in [-1.0, 1.0]:
				var foot := base + side * sign_ * 0.33
				var end := top + side * sign_ * 0.32
				var knuckle := waist + side * sign_ * width
				var bend := foot.lerp(knuckle, 0.51) + aim * 0.13 * sign_
				Ink.line(out, foot, bend, 0.126, HEART)
				Ink.line(out, bend, knuckle, 0.104, MID, 0.44)
				Ink.line(out, knuckle, end, 0.108, PINK, 0.46)
				Hand.far_cubes(out, Hand.facing(end, -sign_ * side - UP * 0.42), 0.59, arm * (0.32 + 0.56 * tight), 0.92, sign_ < 0.0)
				var drop_at := end.lerp(knuckle, fposmod(t * 0.28 + sign_ * 0.19, 1.0))
				out.append(VoxelShape.cube(drop_at, 0.132, GOLD, 0.94))
			if last.is_finite() and waist.distance_to(last) < 1.44:
				_thread(out, last, waist, t, PINK, -arm * 0.45)
			last = waist
			continue
		var hand_at := base + UP * arm * (1.14 + 0.11 * sin(t + base.z))
		Ink.line(out, base - side * 0.31, base + side * 0.31, 0.107, HEART)
		Ink.line(out, base, hand_at, 0.089, Hand.MAIN, 0.39)
		Hand.far_cubes(out, Hand.facing(hand_at, aim), 0.52, arm * 0.74 + 0.1 * sin(t), 0.89)
		if last.is_finite() and hand_at.distance_to(last) < 1.44:
			for n in 4:
				_thread(out, last - UP * (n * arm * 0.237), hand_at - UP * (n * arm * 0.237), t, LILAC, -arm * 0.135)
		last = hand_at
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.053
		for n in 5:
			var d := side.rotated(UP, n * TAU / 5)
			Ink.line(out, at + d * 0.15, at + d * 0.99, 0.121, MID, 0.37)
			Ink.line(out, at + d * 0.99, at + d * 0.73 + d.cross(UP) * 0.25, 0.095, LILAC, 0.64)
			if c.age >= c.trap.arm:
				out.append(VoxelShape.cube(at + d * 0.71 + UP * (0.09 + 0.05 * sin(t + n)), 0.109, PINK, 0.69))
	for q: Dictionary in c.palms:
		var u := clampf((float(c.age) - float(q.born)) / 0.47, 0.0, 1.0)
		Hand.far_cubes(out, Hand.facing(q.at - q.dir * (u * 0.31), q.dir), 0.64 * (1.0 - u * 0.7), 0.23 + 0.77 * u)
	for q: Dictionary in c.flashes:
		var u := clampf((float(c.age) - float(q.born)) / 0.44, 0.0, 1.0)
		var n := 6 if q.cone else 11
		for j in n:
			var angle := lerpf(-0.69, 0.69, j / 5.0) if q.cone else TAU * j / n
			var d := (q.dir as Vector3).rotated(UP, angle)
			var p: Vector3 = q.at + d * sqrt(u) * float(q.r) + UP * sin(u * PI) * 0.21
			Ink.line(out, p - d * 0.38, p, 0.079, MID, 0.46)
			out.append(VoxelShape.cube(p, 0.117, LILAC, 0.73))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		_thread(out, a if reverse else b, b if reverse else a, t, PINK if reverse else LILAC, 0.0)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for n in 8:
			var d := Vector3.RIGHT.rotated(UP, TAU * n / 8.0 + 0.4 * t)
			var a: Vector3 = c.source.torso.global_position + d * 0.39
			Ink.line(out, a - UP * 0.24, a + UP * 0.22, 0.075, LILAC if n % 3 == 0 else MID, 0.46)


static func bank(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.41 if calm else 4.96)
	_field(c, out, t, false)
	var dest: Vector3 = c.centre()
	if dest.is_finite():
		if c.stored > 0.0:
			_orb(c, out, dest, t)
		for q: Dictionary in c.links.values():
			if is_instance_valid(q.p):
				_thread(out, q.p.global_position, dest, t, PINK)
		for q: Dictionary in c.trails:
			_thread(out, q.at, dest, t, GOLD, 0.73)
	for q: Dictionary in c.stains:
		if is_instance_valid(q.p):
			var a: Vector3 = q.p.to_global(q.at)
			for i in 16:
				var d := Vector3.RIGHT.rotated(Vector3.BACK, i * 2.39)
				out.append(VoxelShape.cube(a + d * (0.06 + 0.013 * i), 0.089, MID if i % 3 else PINK, 0.29, 1.0, 0.91))


static func wring(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.28 if calm else 4.23)
	_field(c, out, t, true)
	for q: Dictionary in c.holds.values():
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.to_global(q.local)
		var dir: Vector3 = q.p.global_basis.z
		var k := clampf((float(c.age) - float(q.born)) * 6.2, 0.0, 1.0)
		_pair(out, a, dir, k, t, q.help)
		if not q.help:
			for j in 6:
				var u := fposmod(t * 0.4 + j / 6.0, 1.0)
				var p := a + Vector3.RIGHT.rotated(UP, j * 2.39) * u * 0.27 - UP * u * u * 0.66
				out.append(VoxelShape.cube(p, 0.081 - u * 0.053, PINK if j % 3 == 0 else MID, 0.39, 1.0, 0.94))
