extends RefCounted
## Negative space in flight. At contact the separated corners converge
## on one ochre seam, a stone forms there and real rubble takes over.
const UP := Vector3.UP
const INK := Color("0e1122")
const HEATHER := Color("493455")
const RIM := Color("93809e")
const AMBER := Color("d69b64")
const CHALK := Color("ffd599")
const VEIL := [INK, HEATHER, RIM]
const ROCK := [Color("594444"), Color("926054"), Color("c19066"), Color("514554"), Color("756675")]


static func print_of() -> Dictionary:
	return {"kind":"plaster","colors":[HEATHER, ROCK[0], ROCK[2]],"size":0.081,"fill":0.116,"climb_s":0.079,"burn_s":0.076,"linger_s":0.31}


static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var lit := bool(look.bright)
	var reach := minf(1.04, 0.12 + t * speed)
	for side: float in [-1.0,1.0]:
		var bias := sin(t * 8.38) * 0.31
		for i in 10:
			var u := i / 9.0
			var along := side * (0.033 + sin(u * PI) * 0.147)
			var p := Vector3(along, 0.07 * sin(u * PI * 2.0), u * reach * 0.57).rotated(Vector3.BACK, bias)
			out.append(VoxelShape.cube(p, 0.082 - u * 0.037, CHALK if lit else (INK if i % 3 else HEATHER), 0.41 if lit else 0.0))
		if look.haze or lit:
			for i in 17:
				var v := i / 16.0
				var point := Vector3(0.24 * sin(v * PI + bias), side * 0.17 * cos(v * TAU), v * reach)
				var p := point.rotated(Vector3.BACK, side * (t * 2.75 + 0.64))
				out.append(VoxelShape.cube(p, 0.087 - v * 0.044, RIM if lit else VEIL[i % 3], 0.21 if lit else 0.0))
	out.append(VoxelShape.cube(Vector3.FORWARD * 0.05, 0.071, CHALK if lit else AMBER, 0.0))
	return out


static func chunk(m: float) -> Array:
	return [VoxelShape.cube(Vector3.ZERO, m * 0.91, ROCK[3], 0.0),
		VoxelShape.cube((Vector3.RIGHT * 0.16 + UP * 0.263) * m, 0.68 * m, ROCK[2], 0.0),
		VoxelShape.cube((Vector3.LEFT * 0.32 + Vector3.FORWARD * 0.23) * m, 0.548 * m, ROCK[0], 0.0)]


static func _fang(out: Array, at: Vector3, d: Vector3, width: float, top: float) -> void:
	# Staggered fault lines on the faces of a basalt tooth.
	var r := d.cross(UP)
	for j in 8:
		var u := j / 7.0
		var depth := (0.96 - u * 0.53) * width
		var p := at + UP * top * u + r * u * width * 0.18
		out.append(VoxelShape.cube(p, depth * 0.73, ROCK[posmod(j + 3, 5)], 0.089))
		for side: float in [-1.0,1.0]:
			var face := p + d * depth * side * 0.348
			for i in range(-1,2):
				var tooth := face + r * depth * i * 0.25
				var seam := i == (1 if j in [3,4] else 0)
				out.append(VoxelShape.cube(tooth, depth * (0.217 if seam else 0.262), AMBER if seam else ROCK[posmod(j - i, 5)], 0.48 if seam else 0.074))


static func _billow(out: Array, at: Vector3, d: Vector3, u: float, scale_: float) -> void:
	var r := d.cross(UP)
	var pull := 1.0 - clampf(u * 3.65, 0.0, 1.0)
	var size := scale_ * (1.0 - u)
	for i in 16:
		var k := i % 4 - 1.5
		var n := r.rotated(UP, TAU * i / 16.0)
		var p := at + (n + UP * k * 0.31) * (0.16 + pull * 0.48) * scale_
		out.append(VoxelShape.cube(p, size * 0.204, ROCK[posmod(i + 2,5)], 0.17))
		var arc := n * (0.24 + sqrt(u) * 0.62) + UP * sin(u * PI) * k * 0.14
		out.append(VoxelShape.cube(at + arc * scale_, size * 0.109, AMBER if i % 5 else CHALK, 0.53))
	out.append(VoxelShape.cube(at, size * 0.387, ROCK[3], 0.1))


static func _gate(c: Node, out: Array, d: Vector3, r: Vector3, t: float) -> void:
	for j in int(c.posts.size()):
		var foot: Vector3 = c.posts[j]
		var top := float(c.cfg.gate_h)
		var edge := j == 0 or j == int(c.posts.size()) - 1
		if edge:
			_fang(out, foot + UP * 0.24, d, 0.75, top * 0.79)
		else:
			for i in 7:
				var off := (i - 3.0) * 0.093
				var at := foot + r * off + UP * absf(off * 0.35)
				out.append(VoxelShape.cube(at + UP * 0.12, 0.166, ROCK[i % 5], 0.19))
		# Keep the two teeth solid. The inner wisps are narrow so the
		# floating keystone and both arcs read through them from either side.
		if not edge:
			for i in 13:
				var u := fposmod(t * 0.54 + j * 0.16 + i / 13.0, 1.0)
				var p := foot + UP * (0.12 + u * (top - 0.22))
				p += r * sin(u * TAU + j + t) * 0.091 + d * 0.07 * cos(i + t)
				out.append(VoxelShape.cube(p, 0.18 - 0.076 * u, VEIL[posmod(j + i, 3)], 0.0))
	var middle: Vector3 = c.posts[c.posts.size() >> 1]
	var height := float(c.cfg.gate_h)
	var focus := middle + UP * (height * 0.51 + sin(t * 3.55) * 0.064)
	for side: float in [-1.0, 1.0]:
		for lid: float in [-1.0, 1.0]:
			for i in 15:
				var u := i / 14.0
				var curve := 1.0 - pow(u, 1.6)
				var p := focus + r * side * float(c.cfg.wall_half_m) * u + UP * lid * curve * height * 0.417
				var flow := fposmod(t * 1.57 + u * 1.86, 1.0)
				var size := 0.232 + 0.073 * curve
				out.append(VoxelShape.cube(p, size, VEIL[i % 3], 0.0))
				for face: float in [-1.0, 1.0]:
					var gold := p + d * face * size * 0.53 - UP * lid * size * 0.29
					out.append(VoxelShape.cube(gold, 0.11, CHALK if flow < 0.16 else AMBER, 0.34 + 0.32 * (1.0 - flow)))
	for i in range(-4,5):
		var width := 1.0 - absf(i / 5.0)
		var at := focus + UP * i * 0.134
		out.append(VoxelShape.cube(at, width * 0.65, INK, 0.0))
		for face: float in [-1.0, 1.0]:
			out.append(VoxelShape.cube(at + d * face * width * 0.34, 0.136, CHALK, 0.82))


static func paint(c: Node, out: Array) -> void:
	var d: Vector3 = c.flat_aim()
	var r := d.cross(UP)
	var t: float = c.age
	if not c.posts.is_empty():
		_gate(c,out,d,r,t)
	if not c.tower.is_empty():
		var foot: Vector3 = c.tower.foot
		if c.tower.popped:
			_fang(out, foot + UP * 0.28, d, 1.145, float(c.cfg.pillar_h) - 0.37)
			for side: float in [-1.0,1.0]:
				_fang(out, foot + UP * 0.21 + r * side * 0.398, d, 0.546, 1.32 + 0.29 * side)
		else:
			var u := clampf(t / float(c.cfg.arm_s), 0.0, 1.0)
			for j in 31:
				var p := foot + r.rotated(UP, j * 2.401) * (1.13 - u) + UP * (u * (j % 7) * 0.245 + 0.088)
				out.append(VoxelShape.cube(p, 0.163, VEIL[j % 3], 0.093))
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at
		for side: float in [-1.0,1.0]:
			for j in 9:
				var p := foot + r * side * (0.107 + j * 0.077) + d * (0.266 - j * 0.083) + UP * 0.102
				out.append(VoxelShape.cube(p, 0.131, AMBER if j % 2 else RIM, 0.5))
			_fang(out, foot + r * side * 0.56 - d * 0.415 + UP * 0.113, d, 0.358, 0.41)
		var shadow := foot + UP * (0.39 + sin(t * 3.3) * 0.081)
		out.append(VoxelShape.cube(shadow, 0.162, INK, 0.0))
	for q: Dictionary in c.drops:
		var u := clampf((t - float(q.born)) / float(c.cfg.warning_s), 0.0, 1.0)
		var center: Vector3 = q.from.lerp(q.at, u * u)
		for i in 27:
			var n := d.rotated(UP, i * 2.399 + u * 1.51)
			var p := center + n * ((i % 5) * 0.163 + 0.04) * (1.0 - u) + UP * (i % 4) * 0.15
			out.append(VoxelShape.cube(p, 0.121, VEIL[i % 3] if i % 4 else AMBER, 0.13))
	if not c.ray.is_empty():
		for j in 36:
			var u := fposmod(j / 36.0 + t * 1.21, 1.0)
			var at: Vector3 = c.ray.from.lerp(c.ray.to, u)
			var twist := r * sin(u * 24.0) * 0.126 + UP * cos(u * 24.0) * 0.075
			out.append(VoxelShape.cube(at + twist, 0.119, INK, 0.0))
			out.append(VoxelShape.cube(at - twist, 0.083, HEATHER if j % 4 else AMBER, 0.1))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for side in ["L","R"]:
			var fore: VoxelPart = c.source.by_name.get("forearm" + side)
			if not is_instance_valid(fore) or fore.severed or fore.missing:
				continue
			var center: Vector3 = c.source.hand_world(side)
			for i in 11:
				var away := fore.global_basis.x.rotated(fore.global_basis.y, TAU * i / 11.0 + t * 0.79)
				var at := center + away * 0.132
				out.append(VoxelShape.cube(at, 0.084, ROCK[i % 5], 0.13))
				out.append(VoxelShape.cube(at - fore.global_basis.y * 0.115, 0.072, HEATHER if i % 3 else AMBER, 0.19))
	for q: Dictionary in c.blooms:
		var u := clampf((t - float(q.born))/float(c.cfg.flash_s), 0.0, 1.0)
		_billow(out, q.at, d, u, sqrt(float(q.k)))
