extends RefCounted
## Willows: low forked stems, knuckled roots and split fans of leaves.
## The long droplets become hanging ice, or curl into orange cinders.
const UP := Vector3.UP
const LEAVES := [Color("20615c"), Color("2b975b"), Color("79c548"), Color("c0da60")]
const RAIN := [Color("1c75ab"), Color("39cadb"), Color("afeef5")]
const BARK := [Color("503727"), Color("865137"), Color("b7834b"), Color("643d25")]
const ICE := [Color("4a8eb4"), Color("8fd9ed"), Color("d7f9ff")]
const FIRE := [Color("913614"), Color("f96a0b"), Color("ffbb37")]


static func _twig(out: Array, a: Vector3, b: Vector3, size: float, colors: Array, glow := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / (size * 0.8)))
	for j in n:
		var u := float(j) / n
		out.append(VoxelShape.cube(a.lerp(b, u), size * (1.0 - 0.18 * u), colors[j % colors.size()], glow))


static func _willow(s: Dictionary, out: Array) -> void:
	var at: Vector3 = s.at
	var age := float(s.t)
	var g := float(s.rise)
	var high := float(s.tall)
	var w := float(s.width)
	var wet := float(s.wet) > 0.0
	var frost := float(s.frost) > 0.0
	var hot := float(s.burn) > 0.0
	var gloss := 0.98 if frost or wet else 0.02
	var bark := ICE if frost else BARK
	var leaves := ICE if frost else (FIRE if hot else LEAVES)
	var turn := float(s.n) * 2.39996
	var n := maxi(1, ceili(high * g / (w * 0.35)))
	for j in n:
		var u := (j + 0.5) / n
		var p := at + UP * (high * g * u)
		var size := w * (0.84 - 0.16 * u)
		out.append(VoxelShape.cube(p, size, bark[((j >> 1) + int(s.n)) % bark.size()], 0.0, 1.0, gloss))
		for k in 3:
			var edge := Vector3.RIGHT.rotated(UP, turn + TAU * k / 3.0 + sin(u * 6.0) * 0.36)
			out.append(VoxelShape.cube(p + edge * size * 0.45, w * 0.26, bark[(k + 1) % bark.size()], 0.0, 1.0, gloss))
	for k in 5:
		var angle := turn + TAU * k / 5.0
		var dir := Vector3.RIGHT.rotated(UP, angle)
		_twig(out, at + UP * w * 0.48, at + dir * w * 0.89 + UP * 0.04, w * 0.23, bark)
		var u := smoothstep(0.38, 1.0, g)
		if u < 0.03:
			continue
		var branch := at + UP * (high * g * (0.64 + 0.09 * (k % 3)))
		var fork := branch + (dir * 0.64 + UP * 0.46) * w * u
		var crown := fork + (dir * 0.36 + UP * (0.51 + 0.19 * sin(angle))) * w * u
		_twig(out, branch, fork, 0.25 * w, bark)
		_twig(out, fork, crown, 0.19 * w, bark)
		var sway := 0.0 if frost else sin(2.2 * age + angle) * 0.055
		for j in 3:
			var way := dir.rotated(UP, (j - 1) * 0.83)
			var fan := crown + way * u * w * (0.38 + sway) + UP * w * u * (0.21 if j == 1 else -0.02)
			out.append(VoxelShape.cube(fan, w * u * 0.57, leaves[(k + j) % leaves.size()], 0.53 if hot else 0.1, 1.0, gloss))
			if j != 1:
				continue
			var end := fan + way * 0.16 * w + Vector3.DOWN * w * (0.61 + 0.18 * sin(angle) + sway)
			_twig(out, fan, end, w * 0.19, leaves, 0.54 if hot else 0.12)
			if frost:
				_twig(out, end, end - UP * 0.28, 0.09, ICE, 0.3)
			elif wet:
				var v := fposmod(age * 1.34 + 0.29 * k + turn, 1.0)
				out.append(VoxelShape.cube(end - UP * (end.y - at.y) * v * v, 0.081, RAIN[1 + k % 2], 0.48, 1.0, 1.0))
			elif hot:
				var v := fposmod(age + angle, 1.0)
				out.append(VoxelShape.cube(end + UP * v, 0.13 * (1.0 - v), FIRE[2], 0.95))
	out.append(VoxelShape.cube(at + UP * high * g, w * 0.68, leaves[1], 0.16, 1.0, gloss))


static func _bud(out: Array, at: Vector3, age: float) -> void:
	for i in 6:
		var dir := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
		_twig(out, at + UP * 0.06, at + dir * 0.49 + UP * 0.13, 0.13, LEAVES, 0.1)
		_twig(out, at + dir * 0.36, at + dir * 0.15 + UP * 0.42, 0.11, RAIN, 0.4)
	out.append(VoxelShape.cube(at + UP * (0.41 + 0.05 * sin(age * 2.4)), 0.16, RAIN[2], 0.6))


static func paint(c: Node3D, out: Array) -> void:
	if c.goal.is_finite() or c.left > 0.0:
		var fade := 1.0 if c.goal.is_finite() else minf(1.0, float(c.left) * 3.5)
		for i in range(1, c.road.size()):
			var p: Vector3 = c.road[i]
			var side: Vector3 = (p - c.road[i - 1]).normalized().cross(UP)
			p += UP * 0.055 + side * sin(i * 0.51) * 0.054
			out.append(VoxelShape.cube(p, 0.192 * fade, BARK[i % 4], 0.05))
			out.append(VoxelShape.cube(p + UP * 0.13, 0.105 * fade, LEAVES[2 + i % 2], 0.4))
			if i % 3 == 1:
				out.append(VoxelShape.cube(p + side * (0.17 if i % 2 else -0.17) + UP * 0.1, 0.113 * fade, RAIN[1], 0.5, 1.0, 1.0))
		if c.goal.is_finite():
			_bud(out, c.road[-1], c.age)
	if c.buds_due > 0.0:
		var dir: Vector3 = c.flat_aim().cross(UP)
		for i in range(-2, 3):
			_bud(out, c.centre + dir * float(i) * float(c.cfg.width_m), c.age)
	if not c.trap.is_empty():
		_bud(out, c.trap.at, c.age)
	for s: Dictionary in c.stand.trees:
		_willow(s, out)
	for tip: Dictionary in c.tips:
		var shape := sin(PI * clampf((float(c.age) - float(tip.birth)) / 0.41, 0.0, 1.0))
		_twig(out, tip.foot, (tip.foot as Vector3).lerp(tip.top, shape), 0.13, LEAVES, 0.26)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var t: Transform3D = c.source.torso.global_transform
		for i in 16:
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 16.0)
			var p := dir * 0.31 + UP * 0.15
			_twig(out, t * p, t * (p + dir * 0.09 - UP * (0.2 + (i % 3) * 0.065)), 0.092, LEAVES, 0.15)
			var v := fposmod(float(c.age) + i * 0.61, 1.0)
			out.append(VoxelShape.cube(t * (p + dir * 0.12 - UP * (0.28 + v * v * 0.65)), 0.057, RAIN[2], 0.24, 1.0, 1.0))
