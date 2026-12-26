extends RefCounted
## Forked smoky glass. The gold vanishes after the strike, leaving cool
## bright chipped edges. Every outer tooth uses an actual supported point.
const Wire := preload("res://scripts/duel/pairs/pulse_art.gd")
const UP := Vector3.UP
const GLASS := [Color("193337"), Color("275057"), Color("43787c"), Color("73ae9a")]
const MINT := Color("87ffbf")
const FOAM := Color("e2fff2")
const GOLD := Color("ffcb36")


static func print_of() -> Dictionary:
	return {"kind": "plaster", "colors": GLASS, "cold": [MINT, FOAM], "size": 0.047,
		"fill": 0.16, "emit": 0.62, "climb_s": 0.15, "burn_s": 0.11, "linger_s": 0.53,
		"top": 0.85, "run_m": 0.25}


static func _tooth(out: Array, a: Vector3, b: Vector3, width: float, gleam: float) -> void:
	var dir := a.direction_to(b)
	var side := dir.cross(UP).normalized()
	if side.length_squared() < 0.001:
		side = Vector3.FORWARD
	var n := clampi(ceili(a.distance_to(b) / width * 1.65), 3, 19)
	for j in n:
		var u := float(j) / n
		var p := a.lerp(b, u)
		var s := width * (1.0 - 0.55 * u)
		var edge := gleam > 0.8 and j == n - 2
		out.append(VoxelShape.cube(p, s, GLASS[mini(3, floori(u * 3.85))], 0.13))
		out.append(VoxelShape.cube(p + side * (s * 0.49), s * 0.42, FOAM if edge else MINT, 0.22 + gleam * 0.66))
	out.append(VoxelShape.cube(b, width * 0.31, FOAM, 0.52 + gleam))


static func _crown(out: Array, e: Dictionary, t: float) -> void:
	var age := t - float(e.born)
	var grow := clampf(0.22 + age * 6.75, 0.0, 1.0) * clampf((float(e.until) - t) * 4.85, 0.15, 1.0)
	var foot: Vector3 = e.foot
	var h := float(e.h) * grow
	var body := clampf(h * 0.25, 0.133, 0.33)
	var glint := 0.5 + 0.5 * sin(5.2 * t)
	_tooth(out, foot, foot + UP * h, body, glint)
	for i in e.ribs.size():
		var p: Vector3 = e.ribs[i]
		var dir := foot.direction_to(p).slide(UP).normalized()
		var side := dir.cross(UP)
		var wave := 0.5 + 0.5 * sin(t * 5.6 + 2.71 * i)
		var steps := clampi(ceili(foot.distance_to(p) / 0.14), 3, 15)
		for j in steps:
			var u := float(j) / steps
			var at := foot.lerp(p, u) + side * (0.092 if j > steps / 2 else 0.0)
			out.append(VoxelShape.cube(at - UP * 0.032, 0.147, GLASS[(i + j) % 3], 0.12))
			if j % 3 == 0:
				out.append(VoxelShape.cube(at + UP * 0.054, 0.054, GOLD if age < 0.115 else MINT, 0.27 + wave * 0.34))
		var rise := h * (0.64 + 0.26 * cos(i * 7.45)) if e.r <= 0.0 else (0.43 + 0.14 * sin(i * 8.6)) * grow
		var tip := p + UP * rise + dir * rise * 0.31
		_tooth(out, p, tip, clampf(rise * 0.36, 0.099, 0.183), wave)
		if i % 3 == 0:
			var hinge := p.lerp(tip, 0.52)
			_tooth(out, hinge, hinge + (side * 0.63 + UP) * rise * 0.43, 0.093, 1.0 - wave)
		if e.r > 0.0 and i % 4 == 0:
			var root := foot + UP * h * 0.46
			_tooth(out, root, root + dir * 0.55 + UP * h * (0.21 + 0.13 * sin(i)), 0.173, wave)
	if age < 0.15:
		for i in 14:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 14.0)
			var spark := foot + (d + UP * (0.94 + 0.71 * cos(i * 3.2))) * age * 5.8
			out.append(VoxelShape.cube(spark, 0.103 - age * 0.52, FOAM if i % 2 else GOLD, 1.46))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for s: Dictionary in c.arcs:
		Wire._wire(out, s.a, s.b, t, 0.074)
	for e: Dictionary in c.crowns:
		_crown(out, e, t)
	if not c.trap.is_empty():
		var centre: Vector3 = c.trap.at
		# A low, broken lightning glyph instead of a circle.
		for side: int in [-1, 1]:
			for i in 9:
				var offset := Vector3(0.055 * i - 0.119, 0.04, 0.042 * i + 0.021)
				var p: Vector3 = centre + offset.slide(UP) * side + UP * offset.y
				out.append(VoxelShape.cube(p, 0.089, GLASS[2] if i % 3 else MINT, 0.23))
				if i % 2 == 0:
					_tooth(out, p, p + UP * 0.142, 0.072, 0.3)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for shin: VoxelPart in RuneTrap.shins_of(c.source):
			if not is_instance_valid(shin) or shin.missing or shin.severed:
				continue
			for i in 7:
				var dir := Vector3.RIGHT.rotated(UP, TAU * i / 7.0)
				var p := shin.global_position + dir * 0.104 - UP * 0.16
				_tooth(out, p, p + dir * 0.092 + UP * (0.201 + 0.06 * cos(2.4 * i)), 0.088, 0.5 + 0.5 * sin(i + t * 5.0))
