extends RefCounted
## One gilded fleck inside a three-sided ice needle. In reverse, swept
## amber ribs surround dark liquid until a single frost front breaks out.
const Ice := preload("res://scripts/duel/pairs/bound_ice_art.gd")
const Water := preload("res://scripts/duel/pairs/tide_clock_art.gd")
const UP := Vector3.UP
const GOLD := Color("ffbf4e")
const DEEP := Color("143961")
const BLUE := [Ice.AZURE, Ice.BLUE, Ice.FROST, Ice.WHITE]


static func pay() -> Dictionary:
	return {"kind": "plaster", "colors": [DEEP, Ice.BLUE, GOLD], "cold":[DEEP, Ice.AZURE], "fill":0.091,
		"size":0.053, "top":0.91, "climb_s":0.2, "burn_s":0.32, "linger_s":0.42, "emit":0.39}


static func _fan(out: Array, mid: Vector3, normal: Vector3, r: float, u: float) -> void:
	var flat := normal.cross(UP).normalized() if absf(normal.y) < 0.96 else Vector3.RIGHT
	for i in 6:
		var d := flat.rotated(normal, i * TAU / 6.0)
		var branch := d.cross(normal)
		var lip := mid + d * r * 0.59
		Water.edge(out, mid, mid + d * r, r * 0.19, Ice.FROST, 1.11)
		for j: int in [-1, 1]:
			out.append(VoxelShape.cube(lip + branch * j * r * 0.18, r * 0.14, Ice.BLUE, 0.98))
		if float(i) < u * 6.0:
			out.append(VoxelShape.cube(mid + d * r * 1.24, r * 0.23, GOLD, 1.45))
	out.append(VoxelShape.cube(mid + normal * 0.035, r * 0.54, GOLD, 1.44))


static func carrier(t: float, _speed: float, seed: bool, calm: bool, triple: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	if seed:
		Ice._nail(out, Vector3.BACK * 0.25, Vector3.FORWARD * 0.31, 0.129, t)
		for i in 3:
			var d := Vector3.RIGHT.rotated(Vector3.FORWARD, i * TAU / 3.0 + t * 2.31)
			var foot := d * 0.15 + Vector3.BACK * 0.24
			if triple:
				Ice._nail(out, foot, d * 0.09 + Vector3.FORWARD * 0.21, 0.075, t)
			Water.edge(out, foot, d * 0.067 + Vector3.FORWARD * 0.12, 0.041, GOLD, 1.21)
			out.append(VoxelShape.cube(foot + Vector3.BACK * (0.07 + 0.1 * i), 0.057, Ice.WHITE, 1.3))
	else:
		Water.shell(out, Vector3.ZERO, 0.247, t, 8)
		out.append(VoxelShape.cube(Vector3.ZERO, 0.245, DEEP, 0.38, 1.0, 1.0))
		_fan(out, Vector3.FORWARD * 0.149, Vector3.FORWARD, 0.134, 0.83)
		for i in 5:
			var d := Vector3.RIGHT.rotated(Vector3.FORWARD, i * TAU / 5.0)
			out.append(VoxelShape.cube(d * 0.19 + Vector3.BACK * (0.2 + 0.055 * i), 0.059, GOLD, 0.78))
	return out


static func _common(c: Node, out: Array, jet: Dictionary, seed: bool, t: float) -> void:
	var d: Vector3 = c.flat_aim()
	if not jet.is_empty():
		var a: Vector3 = jet.from
		var b: Vector3 = jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.41), 1, 43)
		for i in n:
			var start := a.lerp(b, float(i) / n)
			var end := a.lerp(b, float(i + 1) / n)
			Water.edge(out, start, end, 0.078, Ice.BLUE if seed else DEEP, 0.64)
			var arc := d.cross(UP) * 0.081 * sin(t * 2.4 + i)
			out.append(VoxelShape.cube(start + arc, 0.085, GOLD if i % 3 else Ice.WHITE, 0.88))
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.07
		_fan(out, at, UP, 0.61, 0.95)
		if seed:
			Ice._nail(out, at, at + UP * 0.63, 0.14, t)
		else:
			Water.glass(out, at + UP * 0.36, d.cross(UP), 0.27, t)
	if c.coat > 0.0 and is_instance_valid(c.source.torso):
		for i in 7:
			var back := d.rotated(UP, TAU * i / 7.0)
			var at: Vector3 = c.source.torso.global_position + back * 0.32
			if seed:
				Ice._nail(out, at - UP * 0.16, at + back * 0.21 + UP * 0.22, 0.096, t)
			else:
				Water.glass(out, at, back.cross(UP), 0.17, t)


static func seeds(c: Node, out: Array) -> void:
	var t := 0.0 if is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion) else float(c.age)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	_common(c, out, c.jet, true, t)
	if not c.front.is_empty():
		for i in 14:
			var way := d.rotated(UP, TAU * i / 14.0)
			var at: Vector3 = c.front.at + way * float(c.front.r)
			Ice._nail(out, at, at + way * 0.46, 0.084, t)
	for s: Dictionary in c.posts:
		var at: Vector3 = s.at
		if c.spec.form == "raise":
			var top := float(c.root_height())
			Ice._nail(out, at, at + UP * top, 0.41, t)
			_fan(out, at + UP * (top - 0.26) - d * 0.15, -d, 0.24, 0.83)
			continue
		var h := float(c.cfg.post_h) * clampf(0.28 + float(c.age) / float(c.cfg.arm_s), 0.25, 1.0)
		for j in range(-2, 3):
			var foot := at + side * j * 0.153
			var tip := foot + UP * (h - absf(float(j)) * 0.078)
			Water.edge(out, foot, tip, 0.172, Ice.BLUE if j % 2 else Ice.AZURE, 0.39)
			Ice._nail(out, tip - UP * 0.33, tip + UP * (0.41 if j == 0 else 0.12), 0.126, t)
		var u := 1.0 - clampf((float(s.get("due", float(c.age) + 0.98)) - float(c.age)) / Tuning.f("combo.time.replay_s"), 0.0, 1.0)
		for sign_: int in [-1, 1]:
			_fan(out, at + UP * h * 0.58 + d * sign_ * 0.21, d * sign_, 0.265, u)
		if s.has("opened"):
			for j in range(-1, 2):
				var base: Vector3 = at + UP * (0.97 + j * 0.31)
				Ice._nail(out, base, base + s.face * float(c.cfg.mag_m) + side * j * 0.12, 0.196, t)
	for m: Dictionary in c.marks.values():
		if not m.stud.holds():
			continue
		var at: Vector3 = m.stud.at()
		var axis: Vector3 = m.stud.out()
		var u := clampf((float(c.age) - float(m.born)) / Tuning.f("combo.time.replay_s"), 0.0, 1.0)
		_fan(out, at + axis * 0.087, axis, 0.122 + 0.069 * u, u)
		for q: Dictionary in m.ends:
			var point: Vector3 = m.stud.part.to_global(q.point)
			var dir: Vector3 = m.stud.part.global_basis * q.dir
			Ice._nail(out, point, point + dir * float(m.length), 0.097, t)
			out.append(VoxelShape.cube(point + dir * float(m.length), 0.043, GOLD, 1.16))
	for q: Dictionary in c.weapons.values():
		var frame: Transform3D = c.court.solid.world_xform(q.piece)
		var u := clampf(1.0 - (float(q.due) - float(c.age)) / Tuning.f("combo.time.replay_s"), 0.0, 1.0)
		Ice._nail(out, frame.origin, frame.origin + frame.basis.z * (0.17 + u * 0.43), 0.105, t)


static func cooling(c: Node, out: Array) -> void:
	var t := 0.0 if is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion) else float(c.age)
	var d: Vector3 = c.flat_aim()
	_common(c, out, c.ray, false, t)
	for s: Dictionary in c.sites:
		var u := clampf(0.33 + float(c.age) / float(s.ready), 0.32, 1.0)
		var p: Vector3 = s.at + UP * 1.11 * u
		var high := 1.16 if c.spec.form == "raise" else 0.67
		for j: int in [-1, 1]:
			var outside := d.cross(UP) * 0.383 * j
			var shoulder := p + outside
			Water.edge(out, p + UP * high * u, shoulder, 0.114, GOLD, 0.88)
			Water.edge(out, shoulder, p - UP * high * u, 0.114, DEEP, 0.48)
			out.append(VoxelShape.cube(shoulder, 0.175, Ice.FROST, 0.73))
		Water.glass(out, p, d.cross(UP), 0.29, t)
	for q: Dictionary in c.pockets:
		var a: Vector3 = q.a
		var b: Vector3 = q.b
		var n := clampi(floori(a.distance_to(b) / 1.33), 0, 11)
		for i in n + 1:
			var mid := a.lerp(b, float(i) / maxi(n, 1))
			var u := 1.0 - clampf((float(q.end) - float(c.age)) / float(c.cfg.window_s), 0.0, 1.0)
			Water.shell(out, mid, float(q.r), t, 7)
			for j in 9:
				var a0 := TAU * j / 9.0
				var ring := Vector3.RIGHT.rotated(UP, a0) * float(q.r) * 0.67
				var drop := mid + ring + UP * (0.24 * sin(a0 * 3.0 + 0.86 * t))
				out.append(VoxelShape.cube(drop, 0.163, DEEP, 0.29, 1.0, 1.0))
				out.append(VoxelShape.cube(drop + UP * 0.097, 0.055, Ice.FROST if u > j / 9.0 else GOLD, 0.68))
	if c.age < c.shine:
		var u := clampf((float(c.shine) - float(c.age)) / 0.54, 0.0, 1.0)
		for pt: Vector3 in c.crystals:
			_fan(out, pt, -d, 0.54 + 0.24 * u, u)
	if is_instance_valid(c.column):
		for i in 13:
			var p: Vector3 = c.anchor + UP * (0.12 + 0.182 * i)
			out.append(VoxelShape.cube(p, float(c.cfg.core_m), Ice.BLUE if i % 3 else Ice.FROST, 0.39, 1.0, 0.96))
		Ice._nail(out, c.anchor + UP * 2.26, c.anchor + UP * 2.78, 0.26, t)
