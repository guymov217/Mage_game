extends RefCounted
## A pale fleck between the hooks of a black crescent. The two silk tails
## unroll in different planes. No flame, travelling lamp or glitter trail.
const UP := Vector3.UP
const INK := Color("0b0e1d")
const SLATE := Color("252941")
const LILAC := Color("505175")
const RIM := Color("859eb9")
const GLINT := Color("c7f6ff")
const DARK := [INK, SLATE, LILAC, RIM]


static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var open := bool(look.bright)
	var span := minf(1.1, 0.34 + speed * t)
	var bank := 0.27 + sin(t * 5.3) * 0.37
	for i in range(-8, 9):
		var a := 0.23 * i
		var axis := Vector3(0.195 * sin(a), 0.028 * sin(2.0 * a), -0.21 * cos(a)).rotated(Vector3.BACK, bank)
		var s := 0.104 - 0.008 * absi(i)
		out.append(VoxelShape.cube(axis, s, GLINT if open else INK, 0.85 if open else 0.0))
		if i % 2 == 0:
			out.append(VoxelShape.cube(axis + UP * s * 0.45, s * 0.65, RIM if open else SLATE, 0.0))
	for sign_ in ([-1.0, 1.0] if open or look.get("haze", false) else []):
		for j in 18:
			var u := j / 17.0
			var a := 6.1 * u - t * 7.0
			var d := Vector3(0.16 * cos(a), 0.087 * sin(a), 0) * float(sign_) * (1.0 - 0.7 * u)
			var p := d + Vector3(0.0, u * u * 0.21, u * span)
			out.append(VoxelShape.cube(p, 0.085 - u * 0.065, RIM if open else DARK[j % 3], 0.35 if open else 0.0))
	out.append(VoxelShape.cube(Vector3(0, 0.05, -0.065), 0.057, GLINT, 0.0))
	return out


static func _floor(c: Node3D, out: Array) -> void:
	var sheet = c.glass
	var lit: bool = sheet.flashed_until > c.age
	var camera := c.get_viewport().get_camera_3d()
	for k: Vector2i in sheet.cells:
		var cell: Dictionary = sheet.cells[k]
		var p: Vector3 = sheet.place(k)
		var n := int(cell.n)
		var u := float(cell.t)
		var fresh := u < 0.24
		# Unlit glass stays flush with the stone. A shallow viewing angle
		# catches a broken seam. Light exposes the entire faceted mosaic.
		var side := is_instance_valid(camera) and absf(p.direction_to(camera.global_position).y) < 0.22
		if not lit and not fresh and n % 7 != 0 and (not side or n % 4 != 0):
			continue
		var s := 0.198 if lit else (0.136 if fresh else 0.071)
		var top := 0.012 if lit else 0.005
		var color := (RIM if n % 3 else LILAC) if lit else (SLATE if fresh or side else INK)
		out.append(VoxelShape.cube(p + UP * (top - s * 0.5), s, color, 0.22 if lit else 0.0, 0.35, 0.85 if lit else 0.0))
		if lit and n % 7 == 0:
			out.append(VoxelShape.cube(p + UP * 0.026, 0.042, GLINT, 0.8))
		elif fresh and n % 4 == 0:
			out.append(VoxelShape.cube(p + UP * (0.045 + sin(u * 13.0) * 0.074), 0.045, RIM, 0.0))


static func _obelisk(s: Dictionary, out: Array) -> void:
	var tall := float(s.h)
	for y in 18:
		var u := y / 17.0
		var side := 0.285 - maxf(0.0, u - 0.68) * 0.62
		var base: Vector3 = s.at + UP * tall * u
		for i in 10:
			var a := TAU * i / 10.0 + 0.8 * u
			var p := base + Vector3(cos(a), 0, sin(a)) * side
			var seam := (i + y / 3) % 5 == 0
			out.append(VoxelShape.cube(p, 0.182, LILAC if seam else DARK[i % 2], 0.0, 0.7, 0.14))
	# A forked cap, with the same empty crescent as the flying wisp.
	for j in range(-7, 8):
		var a := j * 0.28
		var p: Vector3 = s.at + UP * tall + Vector3(sin(a), 1.0 - cos(a), 0) * 0.29
		out.append(VoxelShape.cube(p, 0.112 - 0.008 * absi(j), RIM if j % 3 == 0 else SLATE, 0.0))


static func _cuff(s: Dictionary, out: Array) -> void:
	var p: VoxelPart = s.p
	if not is_instance_valid(p):
		return
	var anchor := p.to_global(s.local)
	var normal := p.global_position.direction_to(anchor)
	if normal.is_zero_approx():
		normal = Vector3.RIGHT
	var side := normal.cross(UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(normal)
	for branch in 5:
		var edge := side.rotated(normal, TAU * branch / 5.0)
		for i in 4:
			var tip := anchor + edge * 0.043 * i + normal * (0.025 + i * 0.014)
			out.append(VoxelShape.cube(tip, 0.075 - 0.01 * i, DARK[i], 0.0))
			if i == 2:
				out.append(VoxelShape.cube(tip + up * 0.039, 0.037, LILAC, 0.0))


static func paint(c: Node3D, out: Array) -> void:
	_floor(c, out)
	if not c.needle.is_empty():
		_obelisk(c.needle, out)
	for s: Dictionary in c.cuffs:
		_cuff(s, out)
	for spark: Dictionary in c._flares:
		var u := (float(c.age) - float(spark.born)) / 0.32
		for i in 9:
			var axis := Vector3.RIGHT.rotated(UP, TAU * i / 9.0)
			var p: Vector3 = spark.at + axis * (0.1 + u * 0.46) + UP * sin(PI * u) * (0.08 + (i % 3) * 0.1)
			out.append(VoxelShape.cube(p, 0.08 - u * 0.052, DARK[i % 4], 0.0))
	if not c.jet.is_empty():
		var d: Vector3 = c.jet.to - c.jet.from
		var side := d.normalized().cross(UP).normalized()
		var length := clampi(ceili(d.length() / 0.072), 2, 200)
		for i in length:
			var u := i / float(length - 1)
			var mid: Vector3 = c.jet.from + d * u
			var a := i * 0.21 - float(c.age) * 6.5
			var off := side * cos(a) * 0.09 + UP * sin(a) * 0.056
			out.append(VoxelShape.cube(mid + off, 0.087, SLATE, 0.0))
			out.append(VoxelShape.cube(mid - off, 0.055, RIM if i % 7 == 0 else INK, 0.0))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for foot: Vector3 in RuneTrap.feet_of(c.source):
			for j in 5:
				var at: Vector3 = foot + UP * (0.06 + j * 0.045) - c.flat_aim() * (0.08 + 0.023 * j)
				out.append(VoxelShape.cube(at, 0.116 - j * 0.017, DARK[j % 4], 0.0))
