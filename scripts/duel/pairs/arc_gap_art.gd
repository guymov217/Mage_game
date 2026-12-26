extends RefCounted
## A gilded sickle carries an electric filament between its two hooked tips.
## On a jump the filament breaks out sideways, then cools on the moving limb.
const Blade := preload("res://scripts/duel/pairs/searing_art.gd")
const GOLD := Color("fff096")
const TARNISH := Color("bb5b1e")
const ARC := Color("f9ce2e")
const CORE := Color("fffef0")
const INDIGO := Color("665ad8")
const SCAR := Color("532239")
const UP := Vector3.UP


static func _wire(out: Array, a: Vector3, b: Vector3, t: float, w: float, amp: float) -> void:
	var side := a.direction_to(b).cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var n := clampi(ceili(a.distance_to(b) / w), 4, 84)
	var wave := floorf(t * 21.0)
	for i in n + 1:
		var u := float(i) / n
		var jitter := sin(wave + floorf(u * 8.0) * 9.3) * sin(PI * u)
		var p := a.lerp(b, u) + (side + UP * 0.42) * jitter * amp
		out.append(VoxelShape.cube(p, w * 1.37, CORE if i % 4 else ARC, 1.7))
		if i % 4 == 0:
			out.append(VoxelShape.cube(p - side * w * 1.4, w * 0.87, INDIGO, 1.4))


static func _hook(out: Array, at: Vector3, way: Vector3, tilt: float, span: float, t: float, n: int) -> void:
	var e := Blade.edge(way, tilt)
	var step := span / n
	for i in range(-n, n + 1):
		var u := float(i) / n
		var shape := 1.0 - u * u
		var pulse := pow(maxf(0.0, cos(u * 5.3 - t * 24.0)), 4.0)
		var p := at + span * (e * u + way * (shape * 0.83 - 0.5))
		out.append(VoxelShape.cube(p, step * 1.42, GOLD.lerp(CORE, pulse), 0.68 + 1.25 * pulse))
		if shape > 0.25:
			out.append(VoxelShape.cube(p - way * step, step * 1.33, TARNISH.lerp(ARC, pulse), 0.52))
		if pulse > 0.6:
			out.append(VoxelShape.cube(p + way * step * (1.4 + pulse), step * 0.86, CORE, 2.15))
	var back := at - way * span * 0.5
	_wire(out, back - e * span, back + e * span, t, step * 0.81, span * 0.19)


static func flying(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	_hook(out, Vector3.ZERO, Vector3.FORWARD, turn, half_m * 1.62, t, 10)
	var e := Blade.edge(Vector3.FORWARD, turn)
	for i in 14:
		var u := fposmod(t * 4.5 + i / 14.0, 1.0)
		var p := e * half_m * (1.6 - u * 0.9) * (-1.0 if i % 2 else 1.0)
		p += Vector3.BACK * (0.1 + u * 0.66) + e.cross(Vector3.FORWARD) * 0.06 * sin(u * TAU)
		out.append(VoxelShape.cube(p, half_m * 0.27 * (1.0 - u), ARC if i % 3 else CORE, 1.55))
	return out


static func _jump(c: Node, out: Array, s: Dictionary) -> void:
	var elapsed: float = c.age - s.born
	var at: Vector3 = s.b
	var live: bool = s.has("p") and is_instance_valid(s.p) and not s.p.missing
	if live:
		at = s.p.to_global(s.lp)
	if elapsed < float(c.cfg.snap_s):
		_wire(out, s.a, at, elapsed, 0.042, 0.077)
		_wire(out, s.a, at + UP * 0.088, elapsed + 0.2, 0.024, 0.051)
	if live:
		var fade := clampf((float(c.cfg.scar_s) - elapsed) * 4.0, 0.0, 1.0)
		var heat := clampf(1.0 - elapsed / 0.41, 0.0, 1.0)
		for i in range(-5, 6):
			var p: Vector3 = at + (s.p.global_basis * s.edge) * i * 0.023
			out.append(VoxelShape.cube(p, 0.035 * fade, SCAR.lerp(ARC, heat), heat))
			if i % 2 and heat > 0.0:
				out.append(VoxelShape.cube(p + UP * 0.06 * heat, 0.026 * heat, CORE, heat * 2.0))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	for s: Dictionary in c.sparks:
		_jump(c, out, s)
	for stuck: Dictionary in c.stuck:
		if is_instance_valid(stuck.b):
			var way: Vector3 = (stuck.b.global_basis * stuck.d).normalized()
			_hook(out, stuck.b.to_global(stuck.a) - way * 0.06, way, 0.0, 0.22, t, 6)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var n := clampi(ceili(a.distance_to(b) / 0.45), 1, 32)
		_wire(out, a, b, t, 0.07, 0.083)
		for i in n:
			var p := a.lerp(b, (i + fposmod(t * 16.0, 1.0)) / n)
			_hook(out, p, c.saw.dir, t * 11.0 + i, 0.13, t, 3)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var crown := foot + UP * float(c.cfg.wall_high_m)
		_wire(out, foot, crown, t + i, 0.068, 0.09)
		for j in 4:
			var u := fposmod(t * (0.34 if i % 2 else -0.34) + j * 0.25, 1.0)
			_hook(out, foot.lerp(crown, u), d if j % 2 else -d, i * 0.5 + t, 0.31, t, 5)
		if i > 0:
			_wire(out, crown, c.posts[i - 1] + UP * float(c.cfg.wall_high_m), t, 0.04, 0.14)
	if c.fan.is_finite():
		var span: float = c.spec.radius_m * minf(1.0, t / float(c.cfg.ring_s))
		for i in 18:
			var v := d.rotated(UP, t * 2.0 + TAU * i / 18.0)
			_hook(out, c.fan + v * span, v, -PI / 6.0, 0.27, t, 5)
	if not c.trap.is_empty():
		var center: Vector3 = c.trap.at + UP * 0.085
		for i in 6:
			var v := d.rotated(UP, TAU * i / 6.0)
			var tip := center + v * float(c.trap.r) * 0.64
			_hook(out, tip, -v, -PI / 6.0, 0.28, t, 6)
			_wire(out, center, tip, t + i, 0.029, 0.045)
	if c.hunt.is_finite():
		var top: Vector3 = c.hunt + UP * float(c.cfg.rise_m) * minf(1.0, t / float(c.cfg.hunt_s))
		_hook(out, top, d.rotated(UP, t * 5.0), 0.0, 0.38, t, 9)
		_wire(out, c.hunt, top, t, 0.054, 0.155)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var p: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(p) and not p.severed:
				for i in 2:
					var v := p.global_basis.x.rotated(p.global_basis.y, i * PI + t * 4.7)
					_hook(out, p.global_position + v * 0.13, v, -PI / 6.0, 0.165, t, 5)


static func glows(c: Node) -> Array:
	var out := []
	for s: Dictionary in c.sparks:
		if c.age - s.born < float(c.cfg.snap_s):
			out.append({"at": s.b, "e": 1.85, "c": ARC, "r": 1.45})
	if c.hunt.is_finite():
		out.append({"at": c.hunt + UP, "e": 1.4, "c": ARC, "r": 1.75})
	if not c.posts.is_empty():
		out.append({"at": c.posts[c.posts.size() >> 1] + UP, "e": 2.3, "c": ARC, "r": 3.1})
	return out
