extends RefCounted
## Orange coal cracks open to reveal a fan of bright cutting lips. Each
## blade drags its own short charcoal tail instead of a continuous burn.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const AMBER := Color("ffc04d")
const RED := Color("dd4314")
const SMOKE := Color("6f6770")
const COAL := Color("38242a")
const UP := Vector3.UP


static func core(t: float, _speed: float, state: Dictionary) -> Array:
	var out := []
	var hot: bool = state.hot
	for i in range(-2, 3):
		for j in range(-2, 3):
			for k in range(-2, 3):
				var offset := Vector3(i, j, k)
				var r := offset.length()
				if r > 2.5 or r < 1.36:
					continue
				var lip := (i + j * 3 + k * 7) % 4 == 0
				var pos := offset.rotated(Vector3.FORWARD, t * 5.2) * (0.081 if hot else 0.058)
				var color := (AMBER if lip else Blade.FIRE.lerp(RED, absf(k) * 0.43)) if hot else SMOKE
				out.append(VoxelShape.cube(pos, 0.094 if hot else 0.058, color, 0.9 if hot else 0.0))
	for i in 15:
		var u := fposmod(i / 15.0 + t * 3.2, 1.0)
		var axis := UP.rotated(Vector3.FORWARD, u * 11.0 - t * 4.0)
		var v := axis * (0.14 - 0.07 * u) + Vector3.BACK * (0.14 + u * 0.75)
		out.append(VoxelShape.cube(v, 0.12 * (1.0 - u), RED if hot and u < 0.47 else SMOKE, 0.39 if hot else 0.0))
	return out


static func _tooth(out: Array, at: Vector3, d: Vector3, angle: float, span: float, t: float, tail := 0.0) -> void:
	var e := Blade.edge(d, angle)
	for i in range(-4, 5):
		var u := i / 4.0
		var v := at + (e * u - d * u * u * 0.53) * span
		out.append(VoxelShape.cube(v, span * 0.31, AMBER if absi(i) <= 2 else Blade.FIRE, 1.0))
		if absi(i) < 3:
			out.append(VoxelShape.cube(v - d * span * 0.31, span * 0.39, RED, 0.57))
	if tail <= 0.0:
		return
	for i in 7:
		var u := (i + fposmod(t * 13.0, 1.0)) / 7.0
		var p := at - d * tail * u + UP * u * u * 0.21 + e * 0.06 * sin(u * 5.7 + angle)
		out.append(VoxelShape.cube(p, (0.096 + 0.083 * u) * (1.0 - u), RED if i == 0 else SMOKE, 0.1))


static func _bud(out: Array, at: Vector3, d: Vector3, scale: float, t: float) -> void:
	var side := Blade.edge(d, -PI / 6.0)
	for i in 7:
		var v := side.rotated(d, TAU * i / 7.0 + t * 0.94)
		var socket := at + v * scale
		out.append(VoxelShape.cube(socket, scale * 0.89, COAL if i % 2 else RED, 0.32))
		_tooth(out, socket + d * scale * 0.71, d, i * 0.87, scale * 0.92, t)
	out.append(VoxelShape.cube(at + d * 0.078, scale * 1.45, AMBER, 1.16))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	for chip: Dictionary in c.chips:
		var elapsed := maxf(t - float(chip.born), 0.0)
		_tooth(out, chip.at, chip.dir, float(chip.roll) + elapsed * 5.0, 0.171, t, minf(0.89, elapsed * 10.0))
	for pop: Dictionary in c.bursts:
		var u := (t - float(pop.born)) / float(c.cfg.smoke_s)
		var right := Blade.edge(pop.d, -PI / 6.0)
		for i in 18:
			var at: Vector3 = pop.at + right.rotated(pop.d, TAU * i / 18.0) * (0.11 + 0.48 * u)
			at += UP * u * (0.47 + 0.16 * sin(i * 7.1))
			out.append(VoxelShape.cube(at, 0.124 * (1.0 - u), RED if u < 0.21 else SMOKE, 0.21))
	for s: Dictionary in c.seams:
		if s.cold or not is_instance_valid(s.p):
			continue
		var p: VoxelPart = s.p
		var at: Vector3 = p.to_global(s.a) + p.global_basis * s.out * 0.061
		for i in range(-3, 4):
			var q: Vector3 = at + p.global_basis * s.edge * i * 0.033
			out.append(VoxelShape.cube(q, 0.044, RED if float(s.t) < 0.48 else COAL, 0.47))
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		for j in 6:
			var rise := (j + fposmod(t * 2.0 + i * 0.31, 1.0)) / 6.0
			out.append(VoxelShape.cube(foot + UP * rise * 1.84, 0.142 * (1.0 - rise * 0.62), RED if j % 2 else Blade.FIRE, 0.64))
		_bud(out, foot + UP * (1.01 + 0.17 * sin(i * 6.9 + t * 2.0)), flat, 0.14, t)
	if c.fan.is_finite():
		var r := minf(1.0, t / float(c.cfg.ring_s)) * float(c.spec.radius_m)
		for i in int(c.cfg.ring_n):
			var d := flat.rotated(UP, TAU * i / float(c.cfg.ring_n))
			_tooth(out, c.fan + d * r, d, sin(i * 1.76), 0.204, t, 0.67)
	if not c.trap.is_empty():
		for i in 7:
			var d := flat.rotated(UP, TAU * i / 7.0)
			var b: Vector3 = c.trap.at + d * float(c.trap.r) * 0.68 + UP * 0.064
			_tooth(out, b, (UP - d).normalized(), -PI / 6.0, 0.22, t)
			for j in 4:
				out.append(VoxelShape.cube(b - d * j * 0.116, 0.093, RED if j % 2 else COAL, 0.42))
		_bud(out, c.trap.at + UP * 0.098, UP, 0.128, t)
	if c.hunt.is_finite():
		var r := clampf(t / float(c.cfg.hunt_s), 0.0, 1.0)
		_bud(out, c.hunt + UP * r * float(c.cfg.rise_m), UP, 0.27, t)
		for i in 13:
			out.append(VoxelShape.cube(c.hunt + UP * i * 0.11 * r, 0.132, RED.lerp(AMBER, i / 13.0), 0.9))
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.097), 1, 210)
		for i in n:
			var u := (i + fposmod(t * 27.0, 1.0)) / n
			out.append(VoxelShape.cube(a.lerp(b, u), 0.09, RED if i % 4 else AMBER, 0.91))
			if i % 9 == 2:
				_tooth(out, a.lerp(b, u), c.saw.dir, u * TAU + t * 5.0, 0.146, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 6:
			var d := flat.rotated(UP, TAU * i / 6.0 + t * 1.6)
			_tooth(out, c.source.torso.global_position + d * 0.34 - UP * 0.19, d, i * 1.7, 0.16, t)
