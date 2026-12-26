extends RefCounted
## A violet orb compresses into layered horizontal ice. A bright rim
## distinguishes the lip from the flat, skateable play surface.
const UP := Vector3.UP
const WHITE := Color("ebffff")
const SILVER := Color("aac7ee")
const LILAC := Color("e6d8ff")
const VIOLET := Color("9474e9")
const BLUE := Color("386caa")
const SKY := Color("6cdcec")
const ICE := [WHITE, SILVER, BLUE, SKY]


static func trace() -> Dictionary:
	return {"kind":"plaster", "colors":[WHITE, LILAC], "cold":[SILVER, SKY], "emit":0.74, "sheen":0.95,
		"fill":0.16, "climb_s":0.09, "burn_s":0.34, "linger_s":0.56, "size":0.059}


static func _orb(out: Array, q: Dictionary, side: Vector3, t: float) -> void:
	var at: Vector3 = q.at
	var remaining := at.distance_to(q.goal)
	var u := smoothstep(0.0, 0.76, remaining)
	var h := float(q.r) * (0.19 + 0.81 * u)
	var w := lerpf(float(q.w) * 0.42, float(q.r), u)
	for i in 32:
		var a := TAU * i / 32.0
		var pos := at + side * (cos(a) * w) + UP * sin(a) * h
		out.append(VoxelShape.cube(pos, 0.098, WHITE if i % 5 == 2 else LILAC, 1.19))
	for j in 5:
		var ray := side.rotated(UP, j * TAU / 5.0 + t * 2.83)
		for i in 9:
			var v := (i - 4) * 0.22
			var point := at + ray * (sqrt(1.0 - v * v) * w * 0.81) + UP * v * h
			out.append(VoxelShape.cube(point, 0.131, SKY if i > 3 else BLUE, 0.47, 1.0, 1.0))
	for i in 24:
		var ray := side.rotated(UP, TAU * i / 24.0 + t * 2.2)
		out.append(VoxelShape.cube(at + ray * (w + 0.19), 0.085, LILAC if i % 2 else VIOLET, 0.86))
	for i in 17:
		var v := i / 17.0
		var curl := side * sin(t * 5.7 - v * 17.1) * 0.12
		var point := at - (q.dir as Vector3) * (0.17 + 1.43 * v) + curl
		out.append(VoxelShape.cube(point, 0.134 - v * 0.094, SKY if i % 2 else SILVER, 0.64))


static func _plate(out: Array, c: Vector3, x: Vector3, y: Vector3, n: Vector3, w: float, d: float, t: float, flat: bool) -> void:
	var columns := ceili(w / 0.127)
	var rows := ceili(d / 0.127)
	var sx := w / columns
	var sy := d / rows
	for i in columns:
		var across := (i + 0.5) * sx - w * 0.5
		for j in rows:
			var rim := i == 0 or i == columns - 1 or j == 0 or j == rows - 1
			var pos := c + x * across + y * ((j + 0.5) * sy - d * 0.5)
			# Broken diagonal glints move over the glass, never the
			# edge the player uses to line up a landing.
			var wave := fposmod(i * 0.11 + j * 0.076 + t * 0.63, 1.0)
			var crack := (i + j + (j / 4)) % 9 == 0
			var colour := SKY if (i + j / 3) % 5 <= 1 else SILVER
			if rim:
				colour = LILAC if (i + j) % 3 == 0 else WHITE
			elif wave > 0.88:
				colour = WHITE
			elif crack:
				colour = BLUE
			out.append(VoxelShape.cube(pos, 0.139, colour, 0.83 if rim else 0.16, 1.0, 0.94))
			if rim:
				out.append(VoxelShape.cube(pos - n * 0.097, 0.131, VIOLET if (i + j) % 2 else BLUE, 0.39))
				if flat and (i * 3 + j * 5) % 7 == 1:
					out.append(VoxelShape.cube(pos - n * (0.22 + 0.046 * sin(t * 4.0 + j)), 0.068, LILAC, 0.74))


static func _beam(out: Array, a: Vector3, b: Vector3, x: Vector3, t: float) -> void:
	var count := mini(141, ceili(a.distance_to(b) / 0.09))
	for j in count:
		var u := float(j) / count
		var pos := a.lerp(b, u) + x * (0.068 * sin(u * 13.1 - t * 8.7))
		out.append(VoxelShape.cube(pos, 0.111, LILAC if j % 4 else WHITE, 0.82))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(UP)
	for b: Dictionary in c.globes:
		if t >= float(b.ready):
			_orb(out, b, side, t)
	for s in c.decks:
		var centre: Vector3 = s.centre()
		var frame: Basis = s.frame
		if s.vertical:
			_plate(out, centre + frame.z * 0.05, frame.x, UP, frame.z, s.size.x, s.size.y, t, false)
		else:
			_plate(out, s.top - UP * 0.066, frame.x, frame.z, UP, s.size.x, s.size.z, t, true)
			if s.role == "tow" and c.beam_to.is_finite():
				_beam(out, c.ev.caster.tip(), s.top, frame.x, t)
			if s.role == "glide":
				for i in 24:
					var u := fposmod(t * 2.81 + i / 24.0, 1.0)
					var pos := centre + frame.z * (0.73 + u * 0.97) + frame.x * sin(i * 3.27) * 0.61
					out.append(VoxelShape.cube(pos, 0.093 - 0.066 * u, WHITE if i % 3 else VIOLET, 0.89))
	if c.pending.is_finite():
		var h := float(c.cfg.wall_h) * smoothstep(0.0, float(c.cfg.wall_arm_s), t)
		_plate(out, c.pending + UP * h * 0.5, side, UP, -axis, float(c.cfg.wall_w), maxf(0.12, h), t, false)
	if not c.trap.is_empty():
		var root: Vector3 = c.trap.at + UP * 0.038
		for sign_: float in [-1.0, 1.0]:
			for j in 8:
				var pos := root + side * sign_ * (0.51 + j * 0.039) + axis * (j * 0.068 - 0.26)
				out.append(VoxelShape.cube(pos, 0.078, LILAC if j % 3 else BLUE, 0.29))
	for q: Dictionary in c.frost.joints:
		if not is_instance_valid(q.p):
			continue
		var p: VoxelPart = q.p
		var amount := smoothstep(0.0, 0.17, t - float(q.born))
		for j in 10:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 10.0)
			for i in 6:
				var loc := (d * 1.28 + UP * (i * 0.35 - 0.88)) * p.half_ext
				var scale_ := 0.083 if i in [0, 5] else 0.061
				out.append(VoxelShape.cube(p.to_global(loc), scale_ * amount, WHITE if i in [0, 5] else SKY, 0.66))
	if c.raised.is_finite() and t < 0.47 and c.told.has("underfoot"):
		_beam(out, c.raised + UP * 0.18, c.told.underfoot + UP * 0.21, side, t)
