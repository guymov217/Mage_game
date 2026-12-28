extends RefCounted
const Edge := preload("res://scripts/duel/pairs/searing_art.gd")
const UP := Vector3.UP
const PLUM := Color("281244")
const ORCHID := Color("a56eff")
const PEARL := Color("fff6ce")
const GILT := Color("ffc056")
const STEEL := Color("7679aa")
const PALE := [Edge.GOLD, PEARL, GILT]


static func look() -> Dictionary:
	return {"chunks":[PLUM, ORCHID, GILT], "sparks":PALE, "light":Edge.GOLD, "n":12}


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":PALE, "cold":[PLUM, ORCHID], "emit":1.15, "size":0.044, "fill":0.095,
		"top":0.65, "climb_s":0.09, "burn_s":0.14, "linger_s":0.32}


static func edge(out: Array, a: Vector3, forward: Vector3, side: Vector3, r: float, t: float, heavy := false) -> void:
	var n := 12 if heavy else 8
	var s := r / float(n)
	for i in range(-n, n + 1):
		var u := float(i) / n
		var c := 1.0 - u * u
		var p := a + side * (u * r) + forward * (r * (c * 0.52 - 0.22))
		var shine := pow(maxf(0.0, cos(t * 8.6 + 3.48 * u)), 8.0)
		out.append(VoxelShape.cube(p, s * 1.31, PEARL, 1.73 + 1.52 * shine))
		if absf(u) < 0.94:
			out.append(VoxelShape.cube(p - forward * s * 1.06, s * 1.36, GILT, 1.0))
			out.append(VoxelShape.cube(p - forward * s * 2.26, s * 1.2, PLUM, 0.48))
		if heavy and absf(u) < 0.79:
			for j in 4:
				out.append(VoxelShape.cube(p - forward * s * (3.32 + j), s * 1.06, ORCHID if j == 2 else STEEL, 0.51))
			if i % 4 == 0:
				out.append(VoxelShape.cube(p - forward * s * 7.1, s * 1.61, Edge.GOLD, 1.13))


static func flying(t: float, _speed: float, turn: float, half_m: float) -> Array:
	var out := []
	var axis := Edge.edge(Vector3.FORWARD, turn)
	edge(out, Vector3.ZERO, Vector3.FORWARD, axis, half_m * 1.76, t)
	for i in 27:
		var u := fposmod(t * 3.87 + i / 27.0, 1.0)
		var p := Vector3.BACK * (0.1 + u * 0.86) + axis * sin(u * TAU * 1.51) * 0.161
		out.append(VoxelShape.cube(p, 0.057 * (1.0 - u * 0.46), ORCHID if i % 3 else Edge.GOLD, 0.96))
	return out


static func line(out: Array, q: Dictionary, t: float) -> void:
	var a: Vector3 = q.a
	var b: Vector3 = q.b
	var n := clampi(ceili(a.distance_to(b) / 0.11), 2, 108)
	var side := a.direction_to(b).cross(UP)
	var fade := clampf((float(q.until) - t) * 4.8, 0.0, 1.0)
	for i in n:
		var u := (float(i) + 0.5) / n
		var p := a.lerp(b, u) + UP * 0.037
		out.append(VoxelShape.cube(p, 0.123 * fade, PLUM, 0.38))
		out.append(VoxelShape.cube(p + UP * 0.063, 0.057 * fade, ORCHID if i % 5 else PEARL, 1.18))
		if i % 3:
			continue
		for j: int in [-1, 1]:
			var v := fposmod(u * 3.16 - t * 1.42, 1.0)
			var chip := p + side * float(j) * (0.07 + v * 0.57) + UP * sin(PI * v) * 0.15
			out.append(VoxelShape.cube(chip, 0.064 * fade, GILT if j == 1 else ORCHID, 1.31))


static func sky(out: Array, q: Dictionary, t: float, height: float) -> void:
	var d: Vector3 = q.axis
	var side := d.cross(UP)
	var u := clampf((t - float(q.born)) / maxf(0.001, float(q.due) - float(q.born)), 0.0, 1.0)
	var r := minf(1.1, float(q.r))
	for i in range(-16, 17):
		var a := i / 16.0
		var p: Vector3 = q.at + side * (a * r) + d * (r * (0.38 - a * a * 0.58))
		out.append(VoxelShape.cube(p + UP * 0.044, 0.097, Edge.GOLD, 0.67 + u))
		out.append(VoxelShape.cube(p + UP * 0.024 - d * 0.114, 0.146, PLUM, 0.37))
		if absf(a) < 0.84:
			out.append(VoxelShape.cube(p + UP * 0.024 - d * 0.23, 0.146, STEEL, 0.41))
	var high := height * (1.0 - u * u * u) if not q.lifted else 2.16 + 0.095 * sin(t * 5.6)
	var centre: Vector3 = q.at + UP * (0.24 + high)
	edge(out, centre, Vector3.DOWN, side, r * 0.78, t, true)
	for i in 8:
		var v := fposmod(i / 8.0 + t * 1.18, 1.0)
		for j: int in [-1, 1]:
			var mote := centre + side * j * r * 0.68 + UP * v
			out.append(VoxelShape.cube(mote, 0.078, ORCHID, 0.76 + 0.25 * u))
