extends RefCounted
const Side := preload("res://scripts/duel/pairs/searing_art.gd")
const Lips := preload("res://scripts/duel/pairs/searing_lips.gd")
const UP := Vector3.UP
const RED := [Color("511327"), Color("b82141"), Color("fc5951")]
const PINK := Color("ffe2bc")


static func point(out: Array, at: Vector3, size: float, tint: Color, light := 0.18) -> void:
	if size > 0.008:
		out.append(VoxelShape.cube(at, size, tint, light, 0.89, 0.82))


# Trace the cut in light while the actual wound is new. Both profiles
# face out from the moving entry point and fade before the next swing.
static func _trace(out: Array, at: Vector3, n: Vector3, t: float, serrated: bool) -> void:
	if t >= 0.82 or n.is_zero_approx():
		return
	var rise := smoothstep(0.0, 0.14, t)
	var fade := 1.0 - smoothstep(0.34, 0.82, t)
	var across := UP.cross(n).normalized()
	if across.is_zero_approx():
		across = Vector3.RIGHT
	var span := (0.22 + 0.17 * rise) * fade
	if serrated:
		# A rack of hooked golden teeth closing in sequence.
		var axis := (across + UP * 0.45).normalized()
		for j in 19:
			var u := j / 9.0 - 1.0
			var heel := at + axis * span * u + n * (0.08 + span * (1.0 - u * u) * 0.49)
			point(out, heel, 0.064 * fade, Color("c75e24"), 0.38)
			if j % 3 == 0:
				var reach := (0.16 + 0.054 * cos(j - 18.0 * t)) * fade
				for k in 3:
					var v := (k + 1) / 3.0
					var tip := heel + (UP * v + n * v * 0.68 - axis * v * v * 0.43) * reach
					point(out, tip, (0.093 - 0.042 * v) * fade, Color("ffe086") if k < 2 else Color("fff5d2"), 0.84)
	else:
		# A single red crescent pouring down from its white rim.
		var bow := (n + across * 0.71).normalized()
		for j in 25:
			var u := j / 12.0 - 1.0
			var belly := 1.0 - u * u
			var q := at + UP * (u * span - t * 0.19) + bow * (0.06 + span * belly * 0.84)
			point(out, q, 0.058 * fade, PINK, 0.86)
			point(out, q - bow * 0.054 * belly, (0.045 + 0.075 * belly) * fade, Color("dc134c"), 0.41)


static func _lip(out: Array, s: Dictionary, serrated: bool) -> void:
	if not Lips.live(s):
		return
	var p: VoxelPart = s.p
	var e: Vector3 = (p.global_basis * (s.edge as Vector3)).normalized()
	var n: Vector3 = (p.global_basis * (s.out as Vector3)).normalized()
	var d := e.cross(n).normalized()
	var at := Lips.place(s) + n * 0.05
	var t: float = s.t
	_trace(out, at, n, t, serrated)
	var phase := smoothstep(0.0, 0.12, t)
	var size := clampf(float(s.len) * 0.24, 0.027, 0.06)
	for j in range(-7, 8):
		var u := j / 7.0
		var mark := at + e * u * float(s.len) * phase
		var split := sin(t * 6.3) * 0.008
		if serrated:
			mark += d * (size if j % 2 == 0 else -size) * 0.48
		else:
			mark += d * u * u * size * 1.74
		point(out, mark, size * 1.42, RED[0], 0.12)
		point(out, mark + d * (size + split), size, RED[2] if serrated else PINK, 0.27)
		if j % 4 == 0:
			var a := fposmod(t * (1.22 if serrated else 0.8) + j * 0.32, 1.0)
			var drop := mark + n * a * 0.18 - UP * a * a * 0.58
			point(out, drop, size * (1.0 - a * 0.67), RED[1], 0.17)
	if s.get("tug", false):
		for j in 7:
			point(out, at + n * j * 0.029, 0.046, PINK if j % 2 else RED[2], 0.38)


static func field(out: Array, c: Node, blade: Callable, bright: Color, toothed: bool) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for s: Dictionary in c.seams:
		_lip(out, s, toothed)
	for s: Dictionary in c.scars:
		_lip(out, s, toothed)
	for stuck: Dictionary in c.stuck:
		if is_instance_valid(stuck.b):
			var dir: Vector3 = (stuck.b.global_basis * (stuck.d as Vector3)).normalized()
			blade.call(out, stuck.b.to_global(stuck.a) - dir * 0.08, dir, 0.18, 0.3, t)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var dir: Vector3 = c.saw.dir
		var count := clampi(ceili(a.distance_to(b) / 0.081), 1, 186)
		for j in count:
			var u := (j + fposmod(t * 28.0, 1.0)) / count
			var q := a.lerp(b, u)
			if toothed:
				q += side * (0.061 if j % 2 == 0 else -0.061)
			else:
				q += UP * sin(u * TAU * 2.0 - t * 9.8) * 0.073
			point(out, q, 0.079, RED[1] if j % 3 else bright, 0.49)
			if j % 15 == 0:
				blade.call(out, q, dir, t * 3.6, 0.146, t)
		blade.call(out, b, dir, sin(t * 11.0), 0.34, t)
	if c.fan.is_finite():
		var r := float(c.spec.radius_m) * minf(1.0, t / float(c.cfg.ring_s))
		for j in 12:
			var dir := flat.rotated(UP, TAU * j / 12.0 + t * (2.71 if toothed else -1.43))
			blade.call(out, c.fan + dir * r - UP * 0.18, dir, -PI / 6.0, 0.14 + r * 0.147, t)
	if c.hunt.is_finite():
		var up := smoothstep(0.0, float(c.cfg.hunt_s), t)
		var q := (c.hunt as Vector3) + UP * float(c.cfg.rise_m) * up
		blade.call(out, q, flat.rotated(UP, t * 9.3), t * 3.8, 0.39, t)
		for k in 32:
			var u := k / 31.0
			var stem := side.rotated(UP, u * 9.0 + t * 5.33)
			point(out, q - UP * u * up + stem * (0.22 + 0.096 * u), (1.0 - 0.56 * u) * 0.085,
				bright if k % 5 == 0 else RED[2], 0.4)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for limb: String in ["forearmR", "forearmL"]:
			var sleeve: VoxelPart = c.source.by_name.get(limb)
			if not is_instance_valid(sleeve) or sleeve.severed or sleeve.missing:
				continue
			for j in 2:
				var at := sleeve.global_position + sleeve.global_basis.y * (j - 0.5) * 0.14
				blade.call(out, at, sleeve.global_basis.y.normalized(), t * 4.0 + j * PI, 0.189, t)


static func lamps(c: Node, tint: Color) -> Array:
	if not c.saw.is_empty():
		return [{"at": c.saw.to, "c": tint, "r": 1.6, "e": 0.78}]
	if c.hunt.is_finite():
		return [{"at": c.hunt + UP * 0.42, "c": tint, "r": 1.65, "e": 0.78}]
	if not c.posts.is_empty():
		return [{"at": c.posts[c.posts.size() >> 1] + UP * 1.05, "c": tint, "r": 3.4, "e": 0.79}]
	return []
