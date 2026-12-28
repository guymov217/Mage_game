extends RefCounted
## Broken flutes of worked bronze frame green oxide, a bright running
## lip and colder hammer marks. Each drip is tethered to the real face.
const Ink := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const DARK := Color("402129")
const DEEP := Color("285153")
const PATINA := Color("53d5a6")
const BRASS := Color("85613d")
const COPPER := Color("d57936")
const RED := Color("ef4115")
const GOLD := Color("ffc149")
const WHITE := Color("fff4bf")
const MELT := [WHITE,GOLD,COPPER,RED]


static func pay() -> Dictionary:
	return {"kind":"plaster", "colors":[GOLD, RED, PATINA], "cold":[DARK, BRASS],
		"size":0.072, "fill":0.1, "climb_s":0.12, "burn_s":0.17, "linger_s":0.25, "emit":0.87, "top":0.58}


static func _stamp(out: Array, a: Vector3, dir: Vector3, k: float, cold: bool) -> void:
	var side := Vector3.RIGHT if dir.slide(UP).length_squared() < 0.04 else dir.cross(UP).normalized()
	var across := side.cross(dir).normalized()
	for i: int in [-1,1]:
		var point := a + across * k * 0.63 * i
		for j: int in [-1,1]:
			var tip := a + side * k * 0.44 * j
			Ink.line(out, tip, point, 0.118 * k, PATINA if cold else GOLD, 0.91)
			Ink.line(out, tip + side * k * 0.178 * j, point + across * k * 0.2 * i, 0.073 * k, DEEP if cold else COPPER, 0.48)
		Ink.line(out, point, point + across * k * 0.29 * i, k * 0.091, PATINA, 1.03)
	out.append(VoxelShape.cube(a, k * 0.185, DEEP if cold else WHITE, 1.02))


static func _rill(out: Array, a: Vector3, b: Vector3, n: Vector3, t: float, scale_: float, cold := false) -> void:
	var length := a.distance_to(b)
	if length < 0.02:
		return
	var tangent := n.cross(UP).normalized()
	var steps := clampi(ceili(length / (0.098 * scale_)), 2, 23)
	var width := clampf(length / steps, 0.071, 0.137) * scale_
	for i in steps:
		var x := float(i) / steps
		var p := a.lerp(b, x) + tangent * sin(4.1 * x + t * 3.0) * width * 0.28
		var gleam := fposmod(x * 1.78 - 2.5 * t, 1.0) < 0.32
		out.append(VoxelShape.cube(p, width * 1.49, DEEP if cold else RED, 0.41, 0.9, 0.4))
		out.append(VoxelShape.cube(p + n * width * 0.46, width, PATINA if cold else (WHITE if gleam else GOLD), 0.61 if cold else 1.14, 0.83, 0.8))
		if i % 5 == 0:
			out.append(VoxelShape.cube(p - tangent * width * 0.76, width * 0.62, PATINA, 0.73))
	out.append(VoxelShape.cube(b, width * 1.68, BRASS if cold else GOLD, 0.96))


static func _wall(out: Array, g: Dictionary, t: float, actual: bool, strip: bool) -> void:
	var h := float(g.high)
	var foot: Vector3 = g.at
	var tip := foot + UP * h
	if actual:
		for i in ceili(h / 0.25):
			var p := foot + UP * (0.122 + i * 0.243)
			out.append(VoxelShape.cube(p, 0.315, BRASS if i % 3 else DEEP, 0.12, 1.0, 0.76))
		for x: int in [-1, 1]:
			Ink.line(out, foot + Vector3.RIGHT * x * 0.135, tip + Vector3.RIGHT * x * 0.135, 0.077, PATINA, 0.64)
	else:
		for i in 6:
			var x := fposmod(i / 6.0 + t * 0.84, 1.0)
			out.append(VoxelShape.cube(foot + UP * x * h, 0.073, GOLD, 0.86))
	for i in range(-3,4):
		var p := tip + Vector3.RIGHT * i * 0.112 + UP * 0.042 * absf(i)
		out.append(VoxelShape.cube(p, 0.138, COPPER if i % 2 else DEEP, 0.34, 1.0, 0.7))
		if not g.poured:
			out.append(VoxelShape.cube(p + UP * 0.083, 0.109, WHITE if i == 0 else GOLD, 1.09))
	if strip:
		_stamp(out, tip + UP * 0.32, Vector3.BACK, 0.38, false)
	else:
		for hand: int in [-1,1]:
			var lip := tip + Vector3.RIGHT * hand * 0.29
			_rill(out, lip, lip - UP * h * 0.45, Vector3.BACK, t + hand, 0.82)


static func _solid(out: Array, q: Dictionary) -> void:
	if not is_instance_valid(q.b) or q.b.broken:
		return
	var h: float = q.size.y
	var w: float = q.size.x
	var foot: Vector3 = q.at
	var n := 5
	for i in n:
		var step := h / n
		var y := step * (i + 0.5)
		var centre := foot + UP * y
		for x in 3:
			for z in 3:
				var p := centre + Vector3(x - 1, 0, z - 1) * w * 0.32
				var color: Color = [DEEP, BRASS, COPPER, BRASS, BRASS, DARK][posmod(i * 13 + x * 7 + z * 23, 6)]
				out.append(VoxelShape.cube(p, w * 0.326, color, 0.14, 1.0, 0.87))
		if i == 1 or i == 4:
			for j in 4:
				var side := Vector3.RIGHT.rotated(UP, j * PI * 0.5)
				var a := centre + side * w * 0.48
				var b := side.cross(UP) * w * 0.44
				Ink.line(out, a - b, a + b, 0.074, PATINA if i == 1 else GOLD, 0.42)
	for side: Vector3 in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
		_stamp(out, foot + UP * 0.73 + side * w * 0.51, side, 0.43, true)


static func _wear(out: Array, q: Dictionary, t: float, strip: bool) -> void:
	if not is_instance_valid(q.p) or not is_instance_valid(q.f):
		return
	var n: Vector3 = (q.p.global_basis * (q.lp as Vector3)).normalized()
	if n.is_zero_approx():
		n = Vector3.BACK
	var side := Vector3.RIGHT if absf(n.y) > 0.89 else n.cross(UP).normalized()
	var root: Vector3 = q.p.to_global(q.lp)
	if not q.began or not strip:
		_stamp(out, root + n * 0.04, n, 0.26, q.cold)
		if strip and not q.cell.is_empty():
			var ad: Dictionary = q.cell.ad
			var stride := maxi(1, ceili(ad.pts.size() / 44.0))
			for i in range(0, ad.pts.size(), stride):
				if ad.on[i]:
					var p: Vector3 = q.p.to_global(ad.pts[i] * 1.06)
					out.append(VoxelShape.cube(p, 0.073, PATINA if q.cold else (RED if i % 3 else GOLD), 0.89))
		else:
			for i in 5:
				var p := root + side * (i - 2) * 0.046 + n * 0.039
				out.append(VoxelShape.cube(p, 0.061, PATINA if q.cold else COPPER, 0.67))
	var before := root + n * 0.046
	for node: Dictionary in q.trail:
		if is_instance_valid(node.p):
			var at: Vector3 = node.p.to_global(node.lp) + n * 0.05
			_rill(out, before, at, n, t, 0.84, q.cold)
			before = at
	if q.began and not q.cold:
		for i in 4:
			var u := fposmod(i * 0.267 + t * 1.54, 1.0)
			out.append(VoxelShape.cube(before - UP * 0.24 * u + side * sin(i * 2.41) * 0.049, 0.064 - 0.027 * u, WHITE if i == 1 else GOLD, 0.93))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := 0.0 if calm else float(c.age)
	for s: Dictionary in c.fronts:
		var n: Vector3 = s.n
		var side := n.cross(UP)
		_stamp(out, s.start + n * 0.023, n if not s.flat else UP, 0.51, false)
		for i: int in [-1,0,1]:
			var offset := side * 0.182 * i
			_rill(out, s.start + offset, s.at + offset + UP * 0.065 * absf(i), n, t + i, 1.0 if i == 0 else 0.74)
	for q: Dictionary in c.hot:
		_wear(out, q, t, c.strip)
	for q: Dictionary in c.resting:
		_solid(out, q)
	for g: Dictionary in c.gates:
		_wall(out, g, t, is_instance_valid(g.post) and not g.post.broken, c.strip)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var count := clampi(ceili(a.distance_to(b) / 0.12), 1, 134)
		for i in count:
			out.append(VoxelShape.cube(a.lerp(b, float(i) / count), 0.134, GOLD if i % 3 else (PATINA if c.strip else RED), 1.15))
	if not c.trap.is_empty():
		_stamp(out, c.trap.at + UP * 0.076, UP, 0.92, c.strip)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for hand in c.source.arm:
			var p: VoxelPart = c.source.arm[hand].fore
			if is_instance_valid(p) and not p.missing and not p.severed:
				for i in 5:
					var d := Vector3.RIGHT.rotated(UP, i * TAU / 5.0 + t * 1.48)
					out.append(VoxelShape.cube(p.to_global(d * 0.104), 0.086, GOLD if c.strip else COPPER, 0.94))
	for q: Dictionary in c.flashes:
		var u := clampf((float(c.age) - float(q.born)) / 0.33, 0.0, 1.0)
		_stamp(out, q.at, (q.d as Vector3).normalized(), 0.55 - 0.29 * u, false)
