extends RefCounted
## Stacked forked blades. The dark spine is pierced at the heel.
## Tiny filings snap into rows when a magnet comes near.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const WHITE := Color("fffde4")
const GOLD := Color("ffdc63")
const STEEL := Color("94a9c9")
const DARK := Color("35455d")
const UP := Vector3.UP


static func _edge(out: Array, p: Vector3, dir: Vector3, rot: float, span: float, t: float, n := 7) -> void:
	var side := Blade.edge(dir, rot)
	var step := span / n
	var normal := dir.cross(side)
	for i in range(-n, n + 1):
		var u := i / float(n)
		var body := 1.0 - u * u
		var tip := p + (side * u + dir * (0.79 * body - 0.47)) * span
		var flash := pow(maxf(0.0, cos(t * 19.0 + u * 5.0)), 5.0)
		out.append(VoxelShape.cube(tip, step * 1.28, GOLD.lerp(WHITE, flash), 1.57 + flash))
		if absf(u) < 0.96:
			out.append(VoxelShape.cube(tip - dir * step * 1.23, step * 1.63, STEEL, 0.21, 1.0, 0.89))
		if absf(u) < 0.76:
			out.append(VoxelShape.cube(tip - dir * step * 2.66, step * 1.18, DARK, 0.13))
		if i % 4 == 0:
			out.append(VoxelShape.cube(tip - dir * step + normal * step, step * 0.68, WHITE, 1.41))
	for k: float in [-1.0, 1.0]:
		for j in 5:
			var a := p + span * (side * k * (0.25 + 0.058 * j) - dir * (0.09 + j * 0.129))
			out.append(VoxelShape.cube(a, step * 1.26, DARK if j < 3 else GOLD, 0.47))


static func flight(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	_edge(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.8, t, 10)
	var side := Blade.edge(Vector3.FORWARD, turn)
	for i in 22:
		var u := fposmod(t * 3.9 + i / 22.0, 1.0)
		var d := -1.0 if i % 2 else 1.0
		var p := side * d * half_m * (1.49 - 0.58 * u + 0.19 * sin(i * 3.8)) + Vector3.BACK * (0.13 + 0.62 * u)
		out.append(VoxelShape.cube(p, half_m * 0.29 * (1.0 - u), WHITE if i % 5 == 1 else STEEL, 1.18 - u))
	return out


static func _grains(out: Array, a: Vector3, b: Vector3, t: float, h: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.049), 4, 56)
	var frame := SolidPieces.basis_fwd(a.direction_to(b))
	for i in n:
		var u := fposmod(t * 1.46 + i / float(n), 1.0)
		var d := frame.x.rotated(frame.z, i * 2.399)
		var p := a.lerp(b, u) + d * h * sin(PI * u)
		var light := i % 4 == 0
		out.append(VoxelShape.cube(p, 0.051 if light else 0.041, WHITE if light else STEEL, 1.38 if light else 0.43))
		out.append(VoxelShape.cube(p + frame.z * 0.033, 0.028, DARK, 0.16))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for g: Dictionary in c.flecks:
		if not g.link.holds():
			continue
		var xf: Transform3D = g.link.frame()
		var a := xf.origin + xf.basis.y * 0.036
		for i in 23:
			var d := xf.basis.x.rotated(xf.basis.y, i * 2.399)
			var u := fposmod(t * 1.17 + i * 0.173, 1.0)
			var p := a + (d + xf.basis.y * 0.44) * (0.026 + u * 0.12)
			out.append(VoxelShape.cube(p, 0.047 - u * 0.016, WHITE if i % 7 == 1 else STEEL, 1.26 - u))
		if g.draw and g.goal.is_finite():
			_grains(out, a, g.goal, t, 0.094)
	for caught: Dictionary in c.chips:
		var u := clampf((t - float(caught.born)) / float(c.cfg.glint_s), 0.0, 1.0)
		_grains(out, caught.a.lerp(caught.b, u), caught.b, t, 0.21 * (1.0 - u))
	for wedge: Dictionary in c.stuck:
		if is_instance_valid(wedge.b):
			_edge(out, wedge.b.to_global(wedge.a), wedge.b.global_basis * wedge.d, 0.0, 0.28, t)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.089), 1, 210)
		for i in n:
			var u := (i + fposmod(t * 38.0, 1.0)) / n
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.094, STEEL if i % 3 else GOLD, 0.93))
			if i % 8 == 3:
				_edge(out, p, c.saw.dir, 0.58 * sin(t * 14.0), 0.179, t, 4)
	for i in c.posts.size():
		var at: Vector3 = c.posts[i]
		var h := float(c.cfg.wall_high_m)
		# Linked chevrons hang from a central spine. Each pair of tips
		# closes inwards just ahead of the next magnetic pulse.
		for j in 20:
			var u := j / 19.0
			var p := at + UP * (0.09 + h * u) + side * (0.051 if j % 2 else -0.051)
			out.append(VoxelShape.cube(p, 0.134, DARK if j % 3 else STEEL, 0.16, 1.0, 0.91))
		for j in 3:
			var u := 0.5 + 0.5 * sin(t * 5.36 - j * 1.2 + i)
			_edge(out, at + UP * (h * (j + 0.58) / 3.0 + 0.08 * u), Vector3.DOWN, -PI / 6.0 - signed_angle(side) + 0.48 * u, 0.421, t, 6)
		for k: float in [-1.0, 1.0]:
			_grains(out, at + UP * 0.78 + flat * k * 0.56, at + UP * 1.1, t, 0.085)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.06
		for i in range(-5, 6):
			for k: float in [-1.0, 1.0]:
				var p := a + side * i * 0.135 + flat * k * (0.18 + 0.042 * absi(i))
				out.append(VoxelShape.cube(p, 0.138, STEEL if absi(i) % 2 else DARK, 0.31))
				if i % 3 == 0:
					_edge(out, p + UP * 0.07, -flat * k, -PI / 6.0, 0.22, t, 5)
	if c.hunt.is_finite():
		var tip: Vector3 = c.hunt + UP * float(c.cfg.rise_m) * minf(1.0, t / float(c.cfg.hunt_s))
		_grains(out, c.hunt, tip, t, 0.16)
		_edge(out, tip, flat.rotated(UP, t * TAU), 0.0, 0.46, t, 10)
	if c.fan.is_finite():
		var r := float(c.spec.radius_m) * minf(1.0, t / float(c.cfg.ring_s))
		for i in 14:
			var d := flat.rotated(UP, TAU * i / 14.0)
			_edge(out, c.fan + d * r, d, -PI / 6.0, 0.16 + 0.19 * r, t, 5)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var arm: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(arm) and not arm.severed:
				_edge(out, arm.global_position, arm.global_basis.z, t * 2.6, 0.24, t, 6)


static func signed_angle(side: Vector3) -> float:
	return Vector3.RIGHT.signed_angle_to(side, UP)


static func glows(c: Node) -> Array:
	var out := []
	for g: Dictionary in c.flecks:
		if g.link.holds() and out.size() < 3:
			out.append({"at": g.link.at(), "c": STEEL, "e": 1.16, "r": 1.57})
	if out.is_empty() and not c.posts.is_empty():
		out.append({"at": c.posts[c.posts.size() >> 1] + UP, "c": GOLD, "e": 1.91, "r": 3.06})
	return out
