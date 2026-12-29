extends RefCounted
## Ribbed bladder, folded calyx, forked stem. Squash along the incident
## velocity and spread the displaced volume into the other two axes.
const Ink := preload("res://scripts/duel/pairs/wing_etch.gd")
const UP := Vector3.UP
const INK := [Color("175946"), Color("54bb63"), Color("b7eb90"), Color("efffb6"), Color("ffac47")]


static func release() -> Dictionary:
	return {"chunks":INK, "sparks":[INK[3], INK[4]], "light":INK[1], "n":13}


static func pay() -> Dictionary:
	return {"kind":"plaster", "colors":INK, "cold":[INK[1], INK[0]], "size":0.068, "fill":0.14,
		"emit":0.55, "climb_s":0.18, "burn_s":0.31, "linger_s":0.62, "top":0.74}


static func seed(t: float, _speed: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO, 0.18, INK[4], 0.88)]
	for i in 5:
		var d := UP.rotated(Vector3.BACK, i * TAU / 5 + t * 6)
		for j in 5:
			var spot := d * (0.09 + 0.018 * j) + Vector3.BACK * (j * 0.072 - 0.05)
			out.append(VoxelShape.cube(spot, 0.12 - 0.014 * j, INK[1 + j % 3], 0.57))
	return out


static func _pod(out: Array, q: Dictionary, t: float, quiet: bool) -> void:
	var since := t - float(q.dent)
	var pulse := exp(-5.1 * since) * sin(since * 22.0) if since < 1.0 else 0.0
	var axis: Vector3 = q.axis
	var squeeze := pulse * (0.32 if quiet else 0.77)
	var spring := Basis(axis.cross(UP).normalized() if absf(axis.y) < 0.98 else Vector3.RIGHT, 0.19 * pulse if not quiet else 0.0)
	var begin := out.size()
	var h: float = q.ext.y
	var r: float = q.radius
	var center: Vector3 = q.mid + axis * r * squeeze * 0.32
	var rows := clampi(ceili(h / r * 8), 7, 15)
	var w := maxf(2.06 * h / rows, r * 0.32)
	for j in rows:
		var y := (j + 0.5) * 2.0 / rows - 1.0
		var waist := sqrt(1.0 - y*y) * (0.89 - y * 0.078)
		var n := 24 if waist > 0.64 else 16
		for i in n:
			var angle := TAU * i / n + y * 0.15
			var rib := i % (n / 8) == 0
			var d := Vector3(cos(angle), 0, sin(angle))
			var local := UP * y * h + d * waist * r * (0.91 if rib else 1.0)
			var col := 0 if y < -0.58 else (1 if rib else 2)
			if not rib and (j == rows - 2 or (j * 17 + i * 13) % 41 == 0):
				col = 3
			out.append(VoxelShape.cube(center + spring * local, w, INK[col], 0.36))
	for end: int in [-1,1]:
		var bud := center + spring * UP * h * end
		out.append(VoxelShape.cube(bud, w * 1.75, INK[0], 0.33))
		for i in 5:
			var d := spring * Vector3.RIGHT.rotated(UP, i * TAU / 5)
			var tip := bud + d * r * 0.66 + UP * r * (0.34 if end < 0 else 0.11 + 0.16 * sin(i * 3.7))
			Ink.line(out, bud, tip, w * 0.65, INK[1])
			out.append(VoxelShape.cube(tip, w * 0.58, INK[4 if end > 0 else 2], 0.72))
	if squeeze != 0.0:
		for i in range(begin, out.size()):
			var delta: Vector3 = out[i][0] - center
			out[i][0] += (delta.slide(axis) * 0.39 - axis * axis.dot(delta)) * squeeze


static func paint(c: Node, out: Array) -> void:
	var time: float = 0.0 if c.quiet else c.age
	for q: Dictionary in c.fields:
		_pod(out, q, c.age, c.quiet)
	var buds: Array = c.marks.duplicate()
	if not c.trap.is_empty():
		buds.append(c.trap)
	for b: Dictionary in buds:
		for i in 8:
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 8.0)
			var base: Vector3 = b.at + UP * 0.06
			var tip := base + dir * float(b.r) * 0.78
			Ink.line(out, base, tip, 0.086, INK[0])
			for s in [-1,1]:
				Ink.line(out, tip, tip - dir.rotated(UP, s * 0.64) * 0.33 + UP * 0.13, 0.083, INK[2])
			out.append(VoxelShape.cube(tip + UP * (0.1 + 0.04 * sin(time * 4 + i)), 0.14, INK[4], 0.82))
	if c.coat > 0.0:
		for i in 8:
			var offset := Vector3.RIGHT.rotated(UP, TAU * i / 8) * 0.29
			_pod(out, {"mid":c.source.torso.global_position + offset, "axis":offset.normalized(),
				"ext":UP * 0.26, "radius":0.127, "dent":-20.0}, time, true)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(int(a.distance_to(b) * 10), 4, 160)
		for i in n:
			var s := fposmod(i + time * 13, n) / n
			var leaf := UP.rotated(c.jet.dir, s * n + time * 3) * 0.074
			out.append(VoxelShape.cube(a.lerp(b, s) + leaf, 0.111, INK[1 + i % 4], 0.84))
