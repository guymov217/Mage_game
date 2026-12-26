extends RefCounted
## Bright enamel, an orange wire on the cutting side, a darkening split behind it.
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
const GOLD := Color("fff096")
const HOT := Color("fff9d9")
const FIRE := Color("ff811e")
const OXIDE := Color("ac3010")
const CHAR := Color("311619")
const UP := Vector3.UP


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [GOLD, FIRE], "cold": [OXIDE, CHAR], "emit": 1.5, "fill": 0.08,
		"size": 0.043, "climb_s": 0.10, "burn_s": 0.18, "linger_s": 0.26, "top": 0.75}


static func edge(way: Vector3, turn: float) -> Vector3:
	var e := way.cross(UP)
	if e.length_squared() < 0.001:
		e = Vector3.RIGHT.slide(way)
	return e.normalized().rotated(way, PI / 6.0 + turn)


static func flying(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	_crescent(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.6, t)
	for i in 7:
		var u := fposmod(t * 4.8 + i * 0.23, 1.0)
		var e := edge(Vector3.FORWARD, turn)
		var at := e * half_m * 1.1 * (-1.0 if i % 2 == 0 else 1.0) + Vector3.BACK * (0.06 + 0.64 * u)
		out.append(VoxelShape.cube(at, half_m * 0.24 * (1.0 - u), FIRE, 1.5 * (1.0 - u)))
	return out


static func _crescent(out: Array, at: Vector3, way: Vector3, turn: float, span: float, t: float, n := 9) -> void:
	var e := edge(way, turn)
	var step := span / n
	for i in range(-n, n + 1):
		var u := float(i) / n
		var mid := 1.0 - u * u
		var lip := at + span * (e * u + way * (mid * 0.65 - 0.42))
		var pulse := pow(maxf(0.0, cos(u * 4.8 - t * 27.0)), 5.0)
		out.append(VoxelShape.cube(lip, step * 1.25, FIRE.lerp(HOT, pulse), 1.5 + 1.5 * pulse))
		if absf(u) < 0.97:
			out.append(VoxelShape.cube(lip - way * step * 1.13, step * (1.0 + mid * 0.6), GOLD, 0.68, 1.0, 0.8))
		if absf(u) < 0.66:
			out.append(VoxelShape.cube(lip - way * step * 2.25, step * 1.1, OXIDE.lerp(GOLD, pulse), 0.22))


static func _split(out: Array, s: Dictionary, cfg: Dictionary) -> void:
	var p: VoxelPart = s.p
	var edge_world: Vector3 = p.global_basis * s.edge
	var face: Vector3 = p.global_basis * s.out
	var at := Lips.place(s) + face * 0.046
	var front := minf(1.0, float(s.t) / float(cfg.run_s))
	var hot := 0.0 if s.cold else clampf((float(cfg.fire_s) - float(s.t)) / 0.4, 0.0, 1.0)
	var life := clampf((float(cfg.char_s) - float(s.t)) / 0.32, 0.0, 1.0)
	for i in range(-8, 9):
		var u := i / 8.0
		var centre := at + edge_world * u * float(s.len)
		var side := edge_world.cross(face)
		for sign_ in [-1.0, 1.0]:
			out.append(VoxelShape.cube(centre + side * float(sign_) * 0.019, 0.031 * life, CHAR, 0.0))
		if absf(u) > front or hot <= 0.0:
			continue
		var tongue := 0.5 + 0.5 * sin(i * 2.71 + float(s.t) * 32.0)
		out.append(VoxelShape.cube(centre + face * 0.025, 0.032 * hot, HOT if front - absf(u) < 0.2 else FIRE, 2.5 * hot))
		if i % 2 == 0:
			out.append(VoxelShape.cube(centre + face * 0.053 + UP * (0.02 + tongue * 0.09), 0.035 * hot, FIRE, 1.2 * hot))


static func paint(c: Node, out: Array, hot_posts := true) -> void:
	var t: float = c.age
	var cfg: Dictionary = c.cfg
	for s: Dictionary in c.seams:
		if Lips.live(s):
			_split(out, s, cfg)
	for lodged: Dictionary in c.stuck:
		if is_instance_valid(lodged.b):
			var b: Breakable = lodged.b
			var way: Vector3 = (b.global_basis * lodged.d).normalized()
			_crescent(out, b.to_global(lodged.a) - way * 0.05, way, 0.0, 0.24, t)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.058), 1, 260)
		for i in n:
			var u := (i + fposmod(t * 37.0, 1.0)) / n
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.068, FIRE, 1.15))
			if i % 4 == 1:
				_crescent(out, p, c.saw.dir, sin(t * 14.0) * 0.6, 0.094, t, 3)
	var flat: Vector3 = c.flat_aim()
	for i in (c.posts.size() if hot_posts else 0):
		var foot: Vector3 = c.posts[i]
		for j in 3:
			var u := fposmod(t * 0.78 + j / 3.0 + i * 0.13, 1.0)
			var p := foot + UP * u * float(cfg.wall_high_m)
			_crescent(out, p, UP, t * 3.2 + i, 0.28, t, 5)
		# Leave a visible gap wherever a real post was doused.
		for j in 12:
			var rise := fposmod(t * 1.7 + j * 0.27 + i * 0.3, 1.0)
			var coal := foot + flat.cross(UP) * (j % 6 - 2.5) * 0.115 + flat * (0.08 if j >= 6 else -0.08)
			out.append(VoxelShape.cube(coal + UP * 0.05, 0.12, CHAR.lerp(OXIDE, rise), 0.32))
			var wick := coal + UP * (0.14 + rise * (0.45 + 0.29 * sin(i + j * 5.0 + t * 5.0)))
			out.append(VoxelShape.cube(wick, 0.134 - rise * 0.093, GOLD.lerp(FIRE, rise), 1.48))
	if c.fan.is_finite():
		var r := float(c.spec.radius_m) * minf(1.0, t / float(cfg.ring_s))
		for i in 18:
			var d := flat.rotated(UP, TAU * i / 18.0 + t * 3.2)
			_crescent(out, c.fan + d * r, d, -PI / 6.0, 0.12 + r * 0.16, t, 6)
	if not c.trap.is_empty():
		for i in 6:
			var d := flat.rotated(UP, TAU * i / 6.0)
			var a: Vector3 = c.trap.at + d * float(c.trap.r) * 0.77
			var ready := clampf(t / float(cfg.arm_s), 0.0, 1.0)
			_crescent(out, a + UP * 0.055, -d, -PI / 6.0 + 0.21 * ready, 0.24, t, 6)
			for j in 4:
				out.append(VoxelShape.cube(a - d * (0.1 + j * 0.09) + UP * 0.045, 0.06, GOLD, ready))
	if c.hunt.is_finite():
		var up := clampf(t / float(cfg.hunt_s), 0.0, 1.0)
		var p: Vector3 = c.hunt + UP * float(cfg.rise_m) * up
		_crescent(out, p, flat.rotated(UP, t * 6.0), t * 4.0, 0.35, t)
		for j in 15:
			var u := fposmod(t * 2.0 + j / 15.0, 1.0)
			var d := flat.rotated(UP, TAU * u * 2.0)
			out.append(VoxelShape.cube(p + d * 0.24 * u - UP * u * up, 0.065 * (1.0 - u), FIRE, 1.4))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var arm: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(arm) and not arm.severed:
				_crescent(out, arm.global_position, arm.global_basis.y, t * 5.0, 0.18, t, 6)
		for i in 6:
			var d := flat.rotated(UP, TAU * i / 6.0 + t * 2.0)
			_crescent(out, c.source.torso.global_position + d * 0.27 - UP * 0.4, d, -PI / 6.0, 0.15, t, 4)


static func glows(c: Node) -> Array:
	var out := []
	for s: Dictionary in c.seams:
		if not s.cold and Lips.live(s) and float(s.t) < float(c.cfg.fire_s):
			out.append({"at": Lips.place(s), "e": 1.8, "c": FIRE, "r": 1.25})
	if c.hunt.is_finite():
		out.append({"at": c.hunt + UP, "e": 1.6, "c": FIRE, "r": 1.9})
	if not c.posts.is_empty():
		out.append({"at": c.posts[c.posts.size() >> 1] + UP, "e": 2.6, "c": FIRE, "r": 3.0})
	return out
