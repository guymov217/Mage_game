extends RefCounted
## Suspended gilt sickles. Pale roots stitch each actual split to its own
## stake. Pull the braid taut and its green heart turns amber from the foot.
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
const UP := Vector3.UP
const SAP := Color("bdec5d")
const JADE := Color("287547")
const PITH := Color("f1ffe0")
const BARK := Color("50312c")
const STRAIN := Color("ff8842")


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [Edge.GOLD, SAP], "cold": [JADE, BARK],
		"fill": 0.054, "size": 0.045, "climb_s": 0.11, "burn_s": 0.23, "linger_s": 0.3, "emit": 0.83, "top": 0.73}


static func _bill(out: Array, at: Vector3, d: Vector3, tilt: float, r: float, t: float, n := 6) -> void:
	var line := Edge.edge(d, tilt)
	for i in range(-n, n + 1):
		var u := float(i) / n
		var centre := 1.0 - u * u
		var step := r / n
		var a := at + line * u * r + d * (centre - 0.57) * r * 0.74
		var spark := 0.5 + 0.5 * sin(u * 4.1 - t * 12.0)
		out.append(VoxelShape.cube(a, step * 1.3, SAP.lerp(PITH, spark), 1.25))
		if absf(u) < 0.95:
			out.append(VoxelShape.cube(a - d * step, step * (1.1 + centre * 0.5), Edge.GOLD, 0.54, 1.0, 0.81))
		if i % 2 == 0 and absf(u) < 0.88:
			out.append(VoxelShape.cube(a - d * step * 2.2, step * 1.2, JADE, 0.21))


static func flying(t: float, _speed: float, turn: float, half_m: float, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	_bill(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.76, t, 9)
	var wing := Edge.edge(Vector3.FORWARD, turn)
	for j in [-1, 1]:
		for i in 11:
			var u := i / 10.0
			var a: Vector3 = wing * (0.53 + sin(u * 6.3 + t * 12.0) * 0.36) * half_m * j + Vector3.BACK * (0.06 + u * 0.54)
			out.append(VoxelShape.cube(a, 0.063 - u * 0.037, JADE if i % 3 == 0 else SAP, 0.55))
	return out


static func _stake(out: Array, base: Vector3, d: Vector3, k: float) -> void:
	for i in 3:
		var dir := d.rotated(UP, i * TAU / 3.0)
		for j in 4:
			var p := base + (dir * (3 - j) * 0.082 + UP * j * j * 0.024) * k
			out.append(VoxelShape.cube(p, 0.104 * k, BARK if j < 2 else JADE, 0.06))
			if j == 2:
				out.append(VoxelShape.cube(p + dir * 0.036, 0.066 * k, SAP, 0.7))


static func _thread(c: Node, s: Dictionary, load_k: float, out: Array, t: float) -> void:
	if not Lips.live(s):
		return
	var foot: Vector3 = c.end_of(s)
	if not foot.is_finite():
		return
	var pos := Lips.place(s)
	var way: Vector3 = s.p.global_basis * s.edge
	var edge: Vector3 = s.p.global_basis * s.out
	var reach := clampf((c.age - s.born) / 0.13, 0.0, 1.0)
	for j in range(-4, 5):
		var at := pos + way * float(s.len) * (j * 0.24) + edge * 0.041
		out.append(VoxelShape.cube(at, 0.046, Edge.GOLD if abs(j) == 4 else SAP, 1.33))
	var n := clampi(ceili(foot.distance_to(pos) / 0.048), 6, 54)
	var axis := (pos - foot).normalized()
	var side := edge.slide(axis).normalized()
	if side.is_zero_approx():
		side = way
	for i in range(0, ceili(n * reach) + 1):
		var u := float(i) / n
		var a := pos.lerp(foot, u)
		var width := (1.0 - load_k) * sin(u * PI)
		var curl := side.rotated(axis, 8.0 * u + t * 2.5) if not axis.is_zero_approx() else side
		a += (curl * 0.068 + edge * 0.18) * width
		var tint := SAP.lerp(STRAIN, smoothstep(0.15, 0.9, load_k + u * 0.28))
		out.append(VoxelShape.cube(a, 0.062, PITH.lerp(tint, 0.78), 0.89))
		if i % 3 == 1:
			out.append(VoxelShape.cube(a + curl * 0.036, 0.047, JADE, 0.32))
	if reach >= 1.0 and not s.has("sleeve"):
		_stake(out, foot, c.flat_aim(), 0.82)


static func paint(c: Node, out: Array) -> void:
	var still: bool = is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t: float = 0.0 if still else c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for q: Dictionary in c.knots.values():
		var load_k := clampf(float(q.force) / Tuning.f("combo.wound_root.tear_force"), 0.0, 1.0)
		for s: Dictionary in q.threads:
			_thread(c, s, load_k, out, t)
	for stuck: Dictionary in c.stuck:
		if is_instance_valid(stuck.b):
			var dir: Vector3 = (stuck.b.global_basis * stuck.d).normalized()
			_bill(out, stuck.b.to_global(stuck.a) - dir * 0.07, dir, 0.0, 0.29, t)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.072), 1, 225)
		for i in n:
			var p := a.lerp(b, (i + fposmod(t * 16.0, 1.0)) / n)
			out.append(VoxelShape.cube(p, 0.084, SAP, 0.74))
			if i % 9 == 0:
				_bill(out, p, c.saw.dir, 0.5 * sin(t * 6.0 + i), 0.14, t, 3)
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		var top := float(c.cfg.wall_high_m) * (1.07 if i % 2 == 0 else 0.83)
		_stake(out, base, d, 1.3)
		for j in 22:
			var u := j / 21.0
			var a := base + UP * u * top + side * sin(5.0 * u + t * 3.0 + i) * 0.062
			out.append(VoxelShape.cube(a, 0.11, JADE if j % 5 != 0 else SAP, 0.38))
		for j in 2:
			var height := top * (0.42 + j * 0.51 + sin(t * 4.0 + i) * 0.047)
			_bill(out, base + UP * height, d, j * 0.65 - 0.89, 0.31, t)
	if c.fan.is_finite():
		var r := float(c.spec.radius_m) * minf(1.0, c.age / float(c.cfg.ring_s))
		for i in 14:
			var dir := d.rotated(UP, TAU * i / 14.0)
			_bill(out, c.fan + dir * r - UP * 0.48, dir, -PI / 6.0, 0.19 + r * 0.12, t)
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at
		_stake(out, foot, d, 1.26)
		for i in 5:
			var dir := d.rotated(UP, i * TAU / 5.0)
			for j in 10:
				var p := foot + dir * j * float(c.trap.r) * 0.079 + dir.cross(UP) * sin(j * 0.78) * 0.086
				out.append(VoxelShape.cube(p + UP * 0.052, 0.108, JADE, 0.25))
			_bill(out, foot + dir * float(c.trap.r) * 0.73 + UP * 0.12, -dir, -PI / 6.0, 0.23, t)
	if c.hunt.is_finite():
		var rise := float(c.cfg.rise_m) * minf(1.0, c.age / float(c.cfg.hunt_s))
		_stake(out, c.hunt, d, 1.4)
		for i in 14:
			var a: Vector3 = c.hunt + UP * rise * (i / 14.0) + side * sin(i * 0.54) * 0.12
			out.append(VoxelShape.cube(a, 0.117, JADE if i % 3 else SAP, 0.48))
		_bill(out, c.hunt + UP * rise, d, t * 3.0, 0.44, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var p: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(p) and not p.severed and not p.missing:
				_bill(out, p.global_position, p.global_basis.y.normalized(), t * 2.4, 0.26, t)


static func glows(c: Node) -> Array:
	var out := []
	for q: Dictionary in c.knots.values():
		if is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			out.append({"at": q.f.torso.global_position, "c": SAP, "r": 1.35, "e": 0.78})
	if not c.posts.is_empty():
		out.append({"at": c.posts[c.posts.size() >> 1] + UP, "c": SAP, "r": 2.1, "e": 1.15})
	return out
