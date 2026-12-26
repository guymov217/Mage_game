extends RefCounted
## The reservoir has a clear middle. Captured stones remain their real
## SolidDraw pieces and are legible behind the rising purple foam.
const UP := Vector3.UP
const LILAC := Color("e6d8ff")
const RIM := Color("ae82ff")
const WHITE := Color("eeffff")
const SKY := Color("68d8fc")
const DEEP := Color("1251af")
const WATER := [WHITE, SKY, LILAC, Color("279cda")]


static func wash() -> Dictionary:
	return {"kind":"plaster", "colors":[LILAC, WHITE], "cold":[SKY, DEEP], "run_m":0.24, "fill":0.18,
		"emit":0.84, "climb_s":0.13, "burn_s":0.27, "linger_s":0.69, "size":0.065}


static func _globe(out: Array, b: Dictionary, axis: Vector3, t: float) -> void:
	var base: Vector3 = b.at
	var r := float(b.r)
	var phase := 0.0 if b.icy else t * 2.6 + float(b.seq) * 2.2
	var breathe := 0.036 * cos(phase * 1.73)
	var n := clampi(roundi(48.0 * r), 27, 64)
	var thick := r * TAU / n
	var front := axis.cross(UP)
	# Two opposing ribbons join above and below the clear centre.
	for i in n:
		var a := TAU * i / n
		var wave := 0.0 if b.icy else sin(a * 5.0 + phase * 3.2) * 0.022
		var radius := r * (1.0 + wave)
		var tilt := UP * sin(a) * (1.0 - breathe)
		var lip := axis * cos(a) * (1.0 + breathe)
		var glint := cos(a * 3.0 + phase * 1.74) > 0.48
		var colour := WHITE if b.icy or glint else LILAC
		out.append(VoxelShape.cube(base + (lip + tilt) * radius, thick * 1.08, colour, 0.86, 1.0, 1.0))
		var other := front * cos(a) + axis * sin(a) * 0.22
		var line := base + (other + tilt) * radius
		if i % 3 != 2:
			out.append(VoxelShape.cube(line, thick * 0.81, SKY if b.icy else RIM, 0.58, 1.0, 0.81))
	# Swirling water settles into a deep blue bowl below the cargo.
	for j in 4:
		var depth := 0.45 + 0.147 * j
		var span := sqrt(1.0 - depth * depth)
		var count := maxi(9, roundi(n * span))
		for i in count:
			var angle := TAU * i / count
			var ray := axis.rotated(UP, angle)
			var ripple := sin(angle * 3.0 + phase * 2.4) * (0.081 - j * 0.018)
			var at := base + (ray * span - UP * (depth + ripple)) * r
			var colour := WHITE if b.icy else (SKY if j == 0 else DEEP)
			out.append(VoxelShape.cube(at, thick * 1.18, colour, 0.36, 1.0, 1.0))
	for j in 21:
		var u := fposmod(j / 21.0 + phase * 0.12, 1.0)
		var ray := axis.rotated(UP, j * 2.49 + phase * 0.58)
		var y := lerpf(-0.55, 0.88, u)
		var pos := base + (UP * y + ray * sqrt(1.0 - y * y)) * r * 0.91
		out.append(VoxelShape.cube(pos, thick * (0.68 - 0.41 * u), WHITE if j % 3 else SKY, 0.77))
	if b.icy:
		for j in 9:
			var ray := axis.rotated(front, j * TAU / 9.0)
			for k in 5:
				out.append(VoxelShape.cube(base + ray * r * (0.78 + k * 0.13), thick * (1.31 - k * 0.21), SKY if k < 2 else WHITE, 0.92))
	for item: Dictionary in b.hold:
		var p: SolidPieces.Piece = item.piece
		if p.state == SolidPieces.GONE:
			continue
		for j in 8:
			var ray := axis.rotated(front, j * TAU / 8.0 + phase)
			out.append(VoxelShape.cube(p.pos + ray * maxf(0.16, p.radius * 1.13), thick * 0.35, LILAC, 1.2))


static func paint(c: Node, out: Array) -> void:
	var axis: Vector3 = c.flat_aim().cross(UP)
	var t: float = c.age
	for b: Dictionary in c.beads:
		_globe(out, b, axis, t)
		if c.beam_end.is_finite():
			var root: Vector3 = c.ev.caster.tip()
			for j in 76:
				var u := j / 76.0
				var p: Vector3 = root.lerp(b.at, u)
				var curl := axis.rotated(c.flat_aim(), t * 13.0 + u * 22.0)
				out.append(VoxelShape.cube(p + curl * (0.04 + 0.21 * u), 0.084, LILAC if j % 2 else SKY, 0.84))
	if not c.trap.is_empty():
		for i in 5:
			var ray := axis.rotated(UP, i * TAU / 5.0)
			for j in 6:
				var p: Vector3 = c.trap.at + ray * float(c.trap.r) * (0.87 - 0.13 * j) + UP * (0.05 + 0.04 * j)
				out.append(VoxelShape.cube(p, 0.124, LILAC if j % 2 else SKY, 0.76))
	for q: Dictionary in c.drops:
		var u := clampf((t - float(q.born)) / float(q.time), 0.0, 1.0)
		var centre: Vector3 = q.from.lerp(q.to, u * u)
		for i in 48:
			var phi := i * 2.4
			var ray := axis.rotated(UP, phi)
			var spread := sqrt((i + 1) / 49.0) * float(q.r)
			var p := centre + ray * spread * (1.0 - u * 0.34) + UP * (cos(phi) * 0.21 + u * 0.25)
			out.append(VoxelShape.cube(p, 0.15 - 0.036 * u, WHITE if q.ice else WATER[i % 4], 0.44))
