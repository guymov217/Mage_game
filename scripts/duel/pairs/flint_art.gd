extends RefCounted
## Split quartz seams, knapped obsidian facets and the white forked flash
## of a fire steel. Every travelling tooth uses its live sector and height.
const SOIL := Color("956046")
const BASALT := Color("313348")
const QUARTZ := Color("f8d5a6")
const SILVER := Color("adbed8")
const WHITE := Color("fffdec")
const UP := Vector3.UP


static func nodule(t: float, _speed: float, radius: float) -> Array:
	var out := []
	# Two rocky halves, split by a broad swirling seam of black glass.
	var turn := Basis(Vector3(0.57, 1.0, 0.25).normalized(), t * 7.2)
	for i in range(-2, 3):
		for j in range(-2, 3):
			for k in range(-2, 3):
				var p := Vector3(i, j, k)
				if p.length_squared() > 6.1 or p.length_squared() < 1.9:
					continue
				var seam := j == 0 or (i == -1 and k == 0)
				var glint := seam and ((i - k) % 3 == 0)
				var c := (QUARTZ if glint else BASALT) if seam else SOIL.lerp(QUARTZ, 0.12 * (j + 2))
				out.append(VoxelShape.cube(turn * p * radius * (0.55 if seam else 0.43), radius * 0.53, c, 0.42 if glint else 0.0))
	for i in 8:
		var a := turn * Vector3.RIGHT.rotated(UP, i * TAU / 8.0)
		_flake(out, a * radius * 1.64, a, turn * Vector3.UP, radius * 0.47)
	return out


static func _flake(out: Array, at: Vector3, dir: Vector3, wide: Vector3, span: float) -> void:
	# Asymmetric arrowhead. A single pale straight blade and a dark stepped back.
	for j in 4:
		var row := at + dir * span * (0.92 - j * 0.57)
		for k in mini(j + 1, 3):
			var p := row + wide * span * (k - 0.45 * j) * 0.5
			var c := WHITE if j == 0 else (SILVER if k == 0 else BASALT)
			out.append(VoxelShape.cube(p, span * 0.62, c, 0.61 if k == 0 else 0.0, 0.75, 0.73))


static func _flash(out: Array, at: Vector3, u: float) -> void:
	for i in 12:
		var d := (Vector3.RIGHT.rotated(UP, i * 2.4) + UP * (0.21 + float(i % 4) * 0.58)).normalized()
		for k in 4:
			var p := at + d * (0.05 + (u * 1.38 - k * 0.043) * (1.0 - 0.23 * (i % 3))) - UP * u * u * 0.58
			out.append(VoxelShape.cube(p, (1.0 - u) * (0.093 - k * 0.016), WHITE.lerp(QUARTZ, u), 2.7 * (1.0 - u)))


static func _strata(out: Array, foot: Vector3, across: Vector3, high: float, width: float, offset: int) -> void:
	var step := high / 8.0
	var side := across.cross(UP)
	var count := maxi(2, ceili(width / 0.21))
	for i in count:
		var flank := foot + across * (((i + 0.5) / count - 0.5) * width)
		var jag := (offset + i) % 2
		for j in 8 - jag:
			var band := (j + offset + i) % 4
			var at := flank + UP * step * (j + 0.5) + side * sin(j * 3.93 + i) * 0.037
			var c := SOIL if j == 0 else (SILVER if band == 0 else BASALT.lerp(SOIL, band * 0.09))
			out.append(VoxelShape.cube(at, maxf(step, width / count) * 1.11, c, 0.0, 0.84, 0.34))
		_flake(out, flank + UP * step * (8.0 - jag), (UP + across * 0.41).normalized(), across, step * 0.73)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for wave: Dictionary in c.waves:
		for i in wave.axis.size():
			var d: Vector3 = wave.axis[i]
			if d == Vector3.ZERO:
				continue
			var at: Vector3 = wave.foot + d * wave.r + UP * wave.lift
			var roll := 0.45 * sin(float(wave.r) * 7.0 + i * 2.4)
			_flake(out, at, d, d.cross(UP).rotated(d, roll), 0.124 if i % 2 else 0.146)
			for j in 3:
				var trail := at - d * minf(float(wave.r), 0.18 + 0.1 * j) - UP * (0.06 * j)
				out.append(VoxelShape.cube(trail, 0.088 - 0.02 * j, QUARTZ if i % 2 else SILVER, 0.19))
	for s: Dictionary in c.flashes:
		_flash(out, s.at, clampf((t - float(s.born)) / float(c.cfg.spark_s), 0.0, 1.0))
	for i in c.blocks.size():
		var b: Dictionary = c.blocks[i]
		_strata(out, b.foot, side, b.height, b.width, i)
	if c.hunt.is_finite():
		var u := clampf(t / float(c.cfg.split_s), 0.01, 1.0)
		var height := float(c.cfg.rise_m) * (1.0 - pow(1.0 - u, 3.0))
		for i in 4:
			var d := flat.rotated(UP, PI * 0.5 * i)
			_strata(out, c.hunt + d * (0.21 + u * u * 0.18), d.cross(UP), height, 0.46, i)
	if not c.trap.is_empty():
		# Four opposed knapped spearheads, with a serrated trail to each point.
		var scale_ := float(c.trap.r)
		for i in 4:
			var d := flat.rotated(UP, TAU * i / 4.0)
			for j in 8:
				var p: Vector3 = c.trap.at + d * scale_ * (0.08 + 0.081 * j) + UP * 0.054
				p += d.cross(UP) * (-0.06 if j % 2 else 0.06)
				out.append(VoxelShape.cube(p, 0.16, SOIL if j % 2 else BASALT, 0.05))
			var lift := 0.15 + (sin(t * 5.0) * 0.045 if t > float(c.trap.arm) else 0.0)
			_flake(out, c.trap.at + d * scale_ * 0.75 + UP * lift, d, d.cross(UP), 0.27)
	if not c.saw.is_empty():
		var root: Vector3 = c.saw.from
		var end: Vector3 = c.saw.to
		var d: Vector3 = c.saw.dir
		var n := clampi(ceili(root.distance_to(end) / 0.115), 1, 150)
		for i in n:
			var u := (i + fposmod(t * 24.0, 1.0)) / n
			var p := root.lerp(end, u)
			out.append(VoxelShape.cube(p, 0.116, SOIL if i % 2 else QUARTZ, 0.18))
			if i % 5 == 0:
				_flake(out, p, d, side.rotated(d, t * 6.0 + i), 0.154)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 10:
			var d := flat.rotated(UP, TAU * i / 10.0 + sin(t * 2.0) * 0.23)
			var p: Vector3 = c.source.torso.global_position + d * 0.34 - UP * (0.21 + 0.08 * (i % 2))
			_flake(out, p, (d - UP).normalized(), d.cross(UP), 0.167)
