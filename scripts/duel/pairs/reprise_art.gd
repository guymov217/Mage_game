extends RefCounted
## Magenta loaded dice become an upright hourglass, with descending
## grains and a gold hand ticking towards zero. The second body appears
## only when the glass empties. Art never advances the gameplay RNG.
const Roll := preload("res://scripts/duel/pairs/reprise_roll.gd")
const SEAM := Color("96eeff")
const GOLD := Color("ffd15f")
const PINK := Color("ff369c")
const VIOLET := Color("71165e")
const PEARL := Color("ffefcd")
const INK := Color("230f32")
const UP := Vector3.UP


static func dust(id: String) -> Dictionary:
	return {"kind": "plaster", "colors": [PINK, INK, Roll.color(id), GOLD], "emit": 0.32,
		"size": 0.049, "fill": 0.15, "climb_s": 0.07, "burn_s": 0.08, "linger_s": 0.32, "top": 0.85, "run_m": 0.21}


static func _die(out: Array, at: Vector3, x: Vector3, y: Vector3, r: float, hue: Color) -> void:
	var z := x.cross(y).normalized()
	for i in range(-1, 2):
		for j in range(-1, 2):
			for k in range(-1, 2):
				var corner := absi(i) + absi(j) + absi(k)
				var c := PEARL if corner == 3 else hue if corner == 1 else VIOLET
				out.append(VoxelShape.cube(at + (x * i + y * j + z * k) * r, r * 1.04, c, 0.94 if corner == 1 else 0.23))
	for i in 8:
		var d := x.rotated(z, TAU * i / 8.0)
		out.append(VoxelShape.cube(at + d * r * 2.15, r * 0.62, PINK, 0.79))


static func flight(t: float, speed: float, hint: String) -> Array:
	var out := []
	var d := Vector3.FORWARD
	var x := Vector3.RIGHT.rotated(d, t * 7.1)
	var y := UP.rotated(d, t * 7.1).rotated(x, t * 4.1)
	var hue := Roll.color(hint)
	_die(out, Vector3.ZERO, x, y, 0.129, hue)
	for i in 26:
		var u := float(i) / 26.0
		var a := x.rotated(d, u * TAU * 1.52) * (0.29 - u * 0.17)
		var p := Vector3.BACK * minf(speed * t, u * 0.84)
		out.append(VoxelShape.cube(p + a, 0.094 - u * 0.064, hue, 0.73))
		out.append(VoxelShape.cube(p - a, 0.086 - u * 0.043, PINK, 0.54))
	return out


static func _clock(out: Array, base: Vector3, side: Vector3, r: float, hue: Color, u: float, t: float) -> void:
	var mid := base + UP * r
	var step := r * 0.19
	var depth := side.cross(UP)
	for i in range(-5, 6):
		var d := float(i) / 5.0
		var width := (0.11 + absf(d) * 0.48) * r
		var at := mid + UP * d * r * 0.84
		for sign_: int in [-1, 1]:
			out.append(VoxelShape.cube(at + side * width * sign_, step, hue if i % 3 else GOLD, 0.51))
		if absi(i) == 5:
			for j in range(-4, 5):
				out.append(VoxelShape.cube(at + side * step * j, step * 1.19, PEARL if absi(j) == 4 else GOLD, 0.61))
		if d > u or d < -1.0 + u:
			for j in range(-1, 2):
				out.append(VoxelShape.cube(at + side * width * 0.48 * j, step * 0.83, PINK if i % 2 else GOLD, 0.76))
	for i in 6:
		var grain := fposmod(t * 1.9 + i / 6.0, 1.0)
		var p := mid - UP * r * grain * 0.9 + depth * step
		out.append(VoxelShape.cube(p, step * 0.47, PEARL, 0.83))
	for i in 24:
		var edge := side.rotated(UP, TAU * i / 24.0)
		var size := step * (1.1 if i % 6 == 0 else 0.66)
		out.append(VoxelShape.cube(base + edge * r * 1.04, size, GOLD if i / 24.0 >= u else INK, 0.39))
	var hand := side.rotated(UP, TAU * u)
	for i in range(1, 7):
		out.append(VoxelShape.cube(base + hand * r * i * 0.16 + UP * step * 0.5, step * 0.74, GOLD, 0.93))


static func _strike(out: Array, s: Dictionary, side: Vector3, t: float, lifetime: float) -> void:
	var c := Roll.color(s.id)
	var u := clampf((t - float(s.born)) / lifetime, 0.0, 1.0)
	var turn := -1.0 if s.again else 1.0
	var size := 1.0 - u
	if not s.wall.is_empty():
		for at: Vector3 in s.wall:
			_clock(out, at, side, maxf(0.12, size), c, u, t)
		return
	var id := String(s.id)
	var n := 12 if id in ["air", "sound", "water"] else 8
	_die(out, s.at, side.rotated(UP, turn * t), UP, 0.133 * size, c)
	for i in n:
		var dir := side.rotated(UP, TAU * i / n + u * turn * 0.63)
		for j in range(1, 6):
			var x := j * 0.2
			var arc := dir * (0.16 + (0.15 + 0.82 * u) * x) * minf(3.5, float(s.r))
			var h := 0.18 + 0.77 * x * (1.0 - u)
			if id in ["blades", "ice", "lightning"]:
				h = x * (1.37 if i % 2 == 0 else 0.31)
				arc *= 0.6 + 0.133 * (j % 2)
			elif id in ["water", "sound", "air"]:
				h *= 0.67 * sin(PI * x)
				arc += dir.cross(UP) * 0.35 * x * x
			elif id in ["earth", "metal", "telekinesis"]:
				h = 0.21 + floorf(x * 3.0) * 0.22
				arc *= 0.67
			var pos: Vector3 = s.at + arc + UP * h * sin(PI * u)
			out.append(VoxelShape.cube(pos, (0.159 - x * 0.07) * size, c if j < 5 else GOLD, 0.58))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var side: Vector3 = c.flat_aim().cross(UP)
	var hue := Roll.color(c.hint)
	if not c.jet.is_empty():
		var n := clampi(ceili(c.jet.from.distance_to(c.jet.to) / 0.091), 2, 163)
		for i in n:
			var mid: Vector3 = c.jet.from.lerp(c.jet.to, float(i) / (n - 1))
			var offset := side.rotated(c.jet.dir, i * 0.46 + t * 7.0) * 0.12
			out.append(VoxelShape.cube(mid + offset, 0.086, PINK, 0.53))
			out.append(VoxelShape.cube(mid - offset, 0.086, hue, 0.72))
			if i % 13 == 0:
				_die(out, mid, side, UP, 0.063, hue)
	if not c.trap.is_empty():
		_clock(out, c.trap.at + UP * 0.06, side, 0.39, hue, 0.0, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 3:
			var at: Vector3 = c.source.torso.global_position + side.rotated(UP, t * 2.0 + TAU * i / 3.0) * 0.53
			_die(out, at, side, UP, 0.079, hue)
	for p: Vector3 in c.posts:
		_clock(out, p, side, 1.34 if c.spec.form == "raise" else 0.86, hue, 0.0, t)
	for mark: Dictionary in c.pending:
		var u := clampf((t - float(mark.born)) / float(c.delay), 0.0, 1.0)
		# Decorative flashes cycle independently of the future roll.
		var glint := PINK.lerp(SEAM, 0.5 * (1.0 + sin(t * 13.0)))
		if not mark.wall.is_empty():
			for p: Vector3 in mark.wall:
				_clock(out, p, side, 0.47, glint, u, t)
		else:
			_clock(out, mark.at, side, 0.53, glint, u, t)
	for s: Dictionary in c.flashes:
		_strike(out, s, side, t, float(c.cfg.fade_s))
	if not c.rewind.is_empty():
		var u := clampf((t - float(c.rewind.born)) / float(c.cfg.rewind_s), 0.0, 1.0)
		_die(out, c.rewind.at.lerp(c.rewind.to, u), side, UP, 0.14 * (1.0 - u), GOLD)
