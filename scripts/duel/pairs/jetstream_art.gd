extends RefCounted
## The nozzle keeps the same bore along its entire axis. The leading shock is
## white and the mint tracers race along fixed rails, never flaring out.
const MINT := [Color("173a53"), Color("188e91"), Color("47e7bf"), Color("b6fff3")]
const TIP := [Color("fff8da"), Color("ffffff"), Color("ffa85b")]
const UP := Vector3.UP


static func _tile(out: Array, p: Vector3, s: float, col: Color, glow_k := 0.31) -> void:
	out.append(VoxelShape.cube(p, s, col, glow_k, 0.82, 0.91))


static func _jet(out: Array, w: Dictionary, age: float, small: bool) -> void:
	var d: Vector3 = w.dir
	var a: Vector3 = w.from
	var u := d.cross(UP).normalized()
	if u.is_zero_approx():
		u = Vector3.RIGHT
	var v := d.cross(u)
	var h := float(w.head)
	var span := h - float(w.tail)
	if span <= 0.01:
		return
	var r := float(w.r)
	var tip := a + d * h
	# Split, stepped white shock disk with a bright speck at the centre.
	var n := 8 if small else 18
	for k in n:
		var ang := (k + age * 2.3) * TAU / n
		var rim := u * cos(ang) + v * sin(ang)
		_tile(out, tip + rim * r * 0.92 - d * 0.22, 0.12, MINT[2 + k % 2])
		if not small and k % 2 == 0:
			_tile(out, tip + rim * r * 0.53 - d * 0.07, 0.15, TIP[0], 0.74)
	_tile(out, tip, 0.16 if small else 0.23, TIP[1], 1.03)
	var rails := 6 if small else 13
	var streaks := clampi(ceili(span / 2.45), 1, 6)
	for i in rails:
		var ang := i * 2.39996
		var shell := 0.98 if i % 3 != 1 else 0.38
		var rib := (u * cos(ang) + v * sin(ang)) * (r * shell)
		for j in streaks:
			var x := fposmod(i * 0.741 + age * (9.8 + i % 3), span / streaks) + j * span / streaks
			var p := a + d * (float(w.tail) + x) + rib
			_tile(out, p, 0.075, TIP[2] if i % 7 == 0 else MINT[3], 0.53)
			for m in (1 if small else 3):
				var back := 0.076 * (1 + m)
				if back < x:
					_tile(out, p - d * back, 0.075 - 0.008 * m, MINT[2 - m / 2])


static func _iris(out: Array, at: Vector3, axis: Vector3, age: float, r: float) -> void:
	var u := axis.cross(UP).normalized()
	if u.is_zero_approx():
		u = Vector3.RIGHT
	var v := axis.cross(u)
	for i in 4:
		var ang := age * 3.4 + i * TAU * 0.25
		for j in 5:
			var arc := ang + 0.18 * j
			var side := u * cos(arc) + v * sin(arc)
			var p := at + side * r * (1.0 - j * 0.113) + axis * r * j * 0.052
			_tile(out, p, r * 0.26, TIP[2] if j == 0 else MINT[3 - j / 2])
	_tile(out, at, r * 0.45, TIP[0], 0.84)


static func paint(out: Array, c: Node) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	for w: Dictionary in c.fronts:
		_jet(out, w, t, c.fronts.size() > 4)
	if not c.steady.is_empty():
		_jet(out, c.steady, t, false)
	for i in c.posts.size():
		var p: Vector3 = c.posts[i]
		for k in 11:
			_tile(out, p + UP * (0.1 + k * 0.15), 0.14, MINT[1 if k % 3 else 0])
		if i % 2 == 0 or i == (c.posts.size() >> 1):
			_iris(out, p + UP * 0.93, d, t, 0.43)
			_tile(out, p + UP * 1.71, 0.14, TIP[2])
	if c.mouth.is_finite():
		_iris(out, c.mouth + UP * 0.08, UP, t, float(c.beam_wide()))
		for i in 4:
			var rail := d.rotated(UP, i * TAU * 0.25)
			for j in 4:
				var y := fposmod(j * 0.26 + t * 2.3, 1.04)
				_tile(out, c.mouth + rail * 0.47 + UP * y, 0.081, MINT[2 + j % 2])
	if not c.trap.is_empty():
		var start: Vector3 = c.trap.at + UP * 0.06
		_iris(out, start, UP, t * 0.4, 0.44)
		var side := d.cross(UP)
		for sign_: float in [-1.0, 1.0]:
			for j in 5:
				_tile(out, start + d * (0.81 - j * 0.085) + side * sign_ * j * 0.09, 0.088, TIP[0])
	if c.coat > 0.0 and is_instance_valid(c.source.torso):
		_iris(out, c.source.torso.global_position + d * 0.25, d, t, 0.35)
	for q: Dictionary in c.tracks.values():
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var p: Vector3 = q.f.torso.global_position
		var axis: Vector3 = q.axis
		for i in 4:
			var off := UP.rotated(axis, TAU * i / 4.0) * 0.32
			for k in 5:
				var x := fposmod(t * 4.2 + k * 0.18, 0.9)
				_tile(out, p + off - axis * x, 0.079 - x * 0.038, MINT[3 if k == 0 else 2])


static func glow(c: Node) -> Array:
	var a := Vector3.INF
	if c.mouth.is_finite():
		a = c.mouth + UP * 0.87
	elif not c.posts.is_empty():
		a = c.posts[c.posts.size() >> 1] + UP
	elif not c.fronts.is_empty():
		var q: Dictionary = c.fronts[0]
		a = q.from + q.dir * q.head
	elif not c.steady.is_empty():
		a = c.steady.from + c.steady.dir * 1.7
	return [] if not a.is_finite() else [{"at": a, "c": MINT[2], "r": 2.63, "e": 0.69}]
