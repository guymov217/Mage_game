extends RefCounted
const UP := Vector3.UP
const SURF := [Color("146592"), Color("179cca"), Color("62e4ee"), Color("baf9ef")]
const ROOT := [Color("2d784d"), Color("7ccc63"), Color("c6ef86")]
const PETAL := [Color("127159"), Color("30b985"), Color("8ce992"), Color("fdd98b")]
const BARK := Color("6f4636")
const MINT := Color("eaffc6")
const SUN := Color("fff09a")


static func fleck(seed: bool) -> Dictionary:
	return {"kind": "plaster", "colors": PETAL if seed else SURF, "cold": ROOT,
		"fill": 0.2 if seed else 0.27, "size": 0.068, "sheen": 0.93,
		"climb_s": 0.24, "burn_s": 0.33, "linger_s": 1.42, "top": 0.73 if seed else 0.96}


static func cube(out: Array, at: Vector3, side: float, color: Color, glow := 0.15) -> void:
	if side > 0.012:
		out.append(VoxelShape.cube(at, side, color, glow, 0.91, 0.88))


static func ribbon(t: float, speed: float) -> Array:
	var out := []
	var length := minf(1.32, t * speed + 0.21)
	for i in 17:
		var u := i / 16.0
		var a := t * 9.8 + u * 5.41
		var at := Vector3(0, -0.08 * u * u, length * u - 0.25)
		var bend := Vector3(cos(a), sin(a), 0) * (0.036 + u * 0.21)
		var size := 0.128 - 0.074 * u
		cube(out, at + bend, size, SURF[i % 3], 0.31)
		cube(out, at - bend, size, SURF[2], 0.39)
		if i % 3 == 0:
			cube(out, at + bend * 1.54, size * 0.72, ROOT[2], 0.64)
	cube(out, Vector3.FORWARD * 0.31, 0.13, SURF[3], 0.75)
	return out


static func _strand(out: Array, a: Vector3, b: Vector3, t: float, seed: bool) -> void:
	var length := a.distance_to(b)
	if length < 0.1:
		return
	var axis := a.direction_to(b)
	var side := axis.cross(UP if absf(axis.y) < 0.98 else Vector3.RIGHT).normalized()
	var n := clampi(ceili(length / 0.085), 3, 170)
	for i in range(2, n + 1):
		var u := float(i) / n
		var mid := a.lerp(b, u)
		var v := side.rotated(axis, u * length * 3.6 - t * 8.0)
		if seed:
			cube(out, mid - UP * sin(PI * u) * 0.14, 0.097, PETAL[i % 3], 0.18)
			if i % 3 == 0:
				cube(out, mid + v * 0.115, 0.074, SURF[3], 0.6)
		else:
			cube(out, mid + v * 0.064, 0.102, SURF[i % 3], 0.25)
			cube(out, mid - v * 0.064, 0.076, ROOT[2] if i % 5 == 0 else SURF[3], 0.41)


static func _water(c: Node, out: Array, seed: bool) -> void:
	var t := float(c.age)
	for k: Vector2i in c.pool.cells:
		var data: Dictionary = c.pool.cells[k]
		var n := int(data.n)
		var p: Vector3 = c.pool.place(k)
		var wave := sin(t * 4.2 + k.x * 0.76 + k.y * 0.37)
		var flash: bool = c.pool.arc.has(k) and t - float(c.pool.flashed) < float(c.cfg.arc_s)
		var col: Color = SURF[2] if wave > 0.87 else (PETAL[0] if seed and n % 5 == 0 else SURF[n % 2])
		cube(out, p - UP * (0.074 - 0.012 * wave), 0.205, SUN if flash and n % 4 == 1 else col, 0.1)
		if flash and n % 6 == 0:
			cube(out, p + UP * (0.16 + 0.11 * wave), 0.071, SUN, 0.96)
		if n % (11 if seed else 7) != 0:
			continue
		var edge: bool = not c.pool.cells.has(k + Vector2i.RIGHT) or not c.pool.cells.has(k + Vector2i.DOWN)
		var scale_ := clampf(float(data.t) * 6.4, 0.0, 1.0) * clampf((float(c.cfg.life_s) - float(data.t)) * 2.7, 0.0, 1.0)
		var side := Vector3.RIGHT.rotated(UP, n * 0.618)
		if seed:
			var mid := p + UP * 0.065
			cube(out, mid, 0.137, PETAL[0])
			cube(out, mid + side * 0.074, 0.084, PETAL[1])
			if edge or n % 4 == 0:
				cube(out, mid + UP * 0.081, 0.091, PETAL[3], 0.61)
				cube(out, mid - side * 0.08 + UP * 0.082, 0.067, MINT, 0.44)
		else:
			# Hooks grow from individual wet cells, never on dry stone.
			var tip := p
			var tall := (0.26 if edge else 0.37 + 0.12 * sin(n)) * scale_
			for i in 6:
				var u := i / 5.0
				tip = p + UP * (0.045 + tall * u) + side * (0.08 * sin(u * 5.2 + wave * 0.42))
				cube(out, tip, 0.093 - u * 0.042, ROOT[0] if i < 3 else ROOT[1])
			cube(out, tip + side * 0.056, 0.096 * scale_, ROOT[2], 0.34)


static func common(c: Node, out: Array, seed: bool) -> void:
	var t := float(c.age)
	_water(c, out, seed)
	if not c.jet.is_empty():
		_strand(out, c.jet.from, c.jet.to, t, seed)
	for w: Dictionary in c.wakes:
		var u := clampf((t - float(w.born)) / 0.61, 0.0, 1.0)
		for i in 29:
			var a := i * 2.4
			var dir: Vector3 = c.flat_aim().rotated(UP, sin(a) * 0.96) if w.get("fan", false) else Vector3.RIGHT.rotated(UP, a)
			var radius := float(w.r) * (0.25 + 0.69 * fposmod(i * 0.618, 1.0))
			var high := 0.13 + sin(u * PI) * (0.48 + 0.63 * absf(sin(a)))
			if w.get("rain", false):
				high = (1.0 - u) * (1.66 + absf(sin(a)) * 1.24)
			else:
				radius *= u
			cube(out, w.at + UP * high + dir * radius, 0.103 - u * 0.069, PETAL[i % 4] if seed else SURF[i % 4], 0.44)
	for mark: Dictionary in c.motes:
		if not is_instance_valid(mark.p):
			continue
		var u := (t - float(mark.born)) / 0.76
		for i in 10:
			var side := Vector3.RIGHT.rotated(UP, i * 2.4 + u * 2.0)
			var at: Vector3 = mark.p.global_position + side * (0.13 + u * 0.16) + UP * (u * (0.88 + 0.27 * sin(i)))
			cube(out, at, 0.08 * (1.0 - u), MINT if i % 3 == 0 else PETAL[2], 0.86)
	if not c.trap.is_empty():
		for i in 7:
			var side := Vector3.RIGHT.rotated(UP, i * 2.4)
			var p: Vector3 = c.trap.at + side * (0.12 + 0.033 * i) + UP * 0.044
			cube(out, p, 0.086, PETAL[1] if seed else SURF[1])
			cube(out, p + side * 0.061 + UP * (0.061 + sin(t * 3.0 + i) * 0.017), 0.055, SUN if seed else ROOT[2], 0.5)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 23:
			var u := fposmod(t * 0.52 + i / 23.0, 1.0)
			var p: Vector3 = c.source.torso.global_position + Vector3.RIGHT.rotated(UP, i * 2.4 + 1.8 * u) * 0.31 + UP * (u - 0.58) * (1.0 if seed else -1.0)
			cube(out, p, 0.064 if seed else 0.05, PETAL[i % 4] if seed else SURF[i % 4], 0.3)


static func cascade(c: Node, out: Array) -> void:
	var t := float(c.age)
	var side: Vector3 = c.flat_aim().cross(UP)
	var banks: Array = c.banks
	var rise := clampf(t * 5.8, 0.0, 1.0)
	# A tall alternating comb of cresting spouts. Deliberate air gaps
	# between the returning threads make it legible against bright stone.
	for i in banks.size():
		var foot: Vector3 = banks[i]
		var high := rise * (float(c.cfg.height_m) - (0.69 if i % 2 == 1 else 0.0) + sin(i + t * 3.6) * 0.12)
		for j in 20:
			var u := j / 19.0
			var mid := foot + UP * (u * high) + side * (sin(t * 4.0 + i + u * 4.2) * u * 0.14)
			cube(out, mid, 0.177 - u * 0.065, SURF[2 if (j + floori(t * 15.0)) % 8 < 3 else 0], 0.2)
			if j % 2 == 0:
				cube(out, mid + side * (0.134 + u * 0.06), 0.082, ROOT[1 if j < 12 else 2], 0.24)
		for j in 10:
			var u := fposmod(j * 0.1 + t * 0.86, 1.0)
			var turn := 1.0 if i % 2 == 0 else -1.0
			var drop := foot + UP * (high * (1.0 - u * u) + 0.34 * sin(u * PI)) + side * (u * turn * 0.57)
			cube(out, drop, 0.115 - u * 0.062, SURF[3], 0.54)
	if c.plant.is_finite():
		for i in 5:
			var spoke := Vector3.RIGHT.rotated(UP, i * TAU / 5)
			for j in 15:
				var u := fposmod(t * 0.78 + j / 15.0, 1.0)
				cube(out, c.plant + UP * (sin(u * PI) * 1.47 + 0.06) + spoke * u * 0.84, 0.119 - u * 0.053, SURF[j % 4], 0.31)
