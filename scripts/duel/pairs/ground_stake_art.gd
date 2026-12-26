extends RefCounted
## A travelling seam of golden current makes the direction of discharge
## visible along the whole stone, even on a ground-only impact.
const Wire := preload("res://scripts/duel/pairs/pulse_art.gd")
const STONE := [Color("493335"), Color("835139"), Color("ac7041"), Color("d69657")]
const GOLD := Color("ffbd22")
const WHITE := Color("fff7af")
const UP := Vector3.UP


static func print_of() -> Dictionary:
	return {"kind": "plaster", "colors": STONE, "cold": [GOLD, WHITE], "size": 0.053,
		"fill": 0.14, "emit": 0.33, "climb_s": 0.1, "burn_s": 0.13, "linger_s": 0.47,
		"top": 0.9, "run_m": 0.19}


static func flight(t: float, speed: float) -> Array:
	var out := []
	var spin := t * 8.0
	for i in 3:
		var centre := Vector3.BACK * ((i - 1) * 0.125)
		out.append(VoxelShape.cube(centre, 0.245, STONE[i], 0.08))
		for j in 7:
			var dir := UP.rotated(Vector3.BACK, spin + TAU * j / 7.0 + 0.31 * i)
			var ray := centre + dir * (0.197 if i == 1 else 0.149)
			out.append(VoxelShape.cube(ray, 0.137 if j % 3 else 0.165, STONE[(i + j) % 4], 0.09))
			out.append(VoxelShape.cube(ray + Vector3.BACK * 0.078, 0.061, GOLD, 1.16))
	var wake := minf(t * speed, 1.69)
	for j: int in [-1, 1]:
		var a := UP.rotated(Vector3.BACK, spin) * j
		Wire._wire(out, a * 0.23, Vector3.BACK * wake + a * 0.355, t, 0.045)
	return out


static func _post(out: Array, e: Dictionary, t: float) -> void:
	var h := float(e.h)
	var base: Vector3 = e.foot
	var a := t - float(e.born)
	var shine := clampf((float(e.until) - t) * 3.0, 0.0, 1.0)
	var lit := shine if e.live else 0.0
	var top := base + UP * h * minf(1.0, 0.35 + a * 6.0)
	var n := maxi(1, ceili(h / 0.187))
	for i in n:
		var u := (i + 0.48) / n
		var core := base.lerp(top, u)
		var width := lerpf(0.435, 0.194, u) if n > 1 else 0.155
		out.append(VoxelShape.cube(core, width, STONE[(i * 3 + 1) % 4], 0.045))
		for j in 3:
			var d := Vector3.RIGHT.rotated(UP, TAU * j / 3.0 + i * 0.29)
			var offset := d * width * 0.67
			out.append(VoxelShape.cube(core + offset * 0.81, width * 0.6, STONE[(j + i) % 4], 0.066))
			var hot := fposmod(u + t * 1.85, 1.0) < 0.25
			out.append(VoxelShape.cube(core + offset, 0.082, (WHITE if hot else GOLD) if e.live else STONE[1], lit * (1.45 if hot else 0.64)))
	if h > 0.4:
		for side: int in [-1, 1]:
			var branch := Vector3.RIGHT * side
			for j in 3:
				var pos := top + branch * (0.12 + minf(1.0, j) * 0.115) + UP * (j - 1) * 0.12
				out.append(VoxelShape.cube(pos, 0.158, STONE[2], 0.08))
			if e.live:
				Wire._wire(out, top + branch * 0.235 + UP * 0.193, top, t, 0.044)
	if not e.live:
		return
	for i in 4:
		var axis := Vector3.RIGHT.rotated(UP, i * PI / 2.0 + 0.52)
		for j in 6:
			var v := 0.085 + j * 0.121
			var p := base + axis * v + axis.cross(UP) * (0.134 if j >= 3 else 0.0)
			var pulse := int(t * 13.0 + i * 2) % 6 == j
			out.append(VoxelShape.cube(p, 0.146 if j < 4 else 0.106, STONE[(i + j) % 3], 0.07))
			out.append(VoxelShape.cube(p + UP * 0.082, 0.093 if pulse else 0.061, WHITE if pulse else GOLD, lit * (1.27 if pulse else 0.75)))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for e: Dictionary in c.posts:
		_post(out, e, t)
		if c.spec.form == "wall" and e.live and t < float(c.cfg.wall_arm_s):
			var tip: Vector3 = e.foot + UP * float(e.h) * (t / float(c.cfg.wall_arm_s))
			for j in 4:
				var d := Vector3.RIGHT.rotated(UP, TAU * j / 4.0 + t * 8.0)
				out.append(VoxelShape.cube(tip + d * 0.26, 0.103, WHITE, 1.41))
	for s: Dictionary in c.arcs:
		Wire._wire(out, s.a, s.b, t + float(s.born), 0.068)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		Wire._wire(out, a, b, t, 0.072)
		for j in 21:
			var pos := a.lerp(b, fposmod(t * 1.74 + j / 21.0, 1.0))
			out.append(VoxelShape.cube(pos + UP * sin(2.76 * j) * 0.065, 0.122, STONE[j % 4], 0.096))
	if c.coat > 0.0 and is_instance_valid(c.source):
		var p: Vector3 = c.source.torso.global_position
		for j in 6:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 6 + t * 0.97)
			var at := p + d * 0.405 + UP * (0.19 * sin(j * 2.27 + t * 3.4))
			for k in 3:
				out.append(VoxelShape.cube(at + UP * (k - 1) * 0.127, 0.15 - k * 0.018, STONE[k], 0.11))
			Wire._wire(out, at + UP * 0.21, at - UP * 0.142, t, 0.049)
