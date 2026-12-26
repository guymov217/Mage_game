extends RefCounted
## Forked gold current inside hard blue rain. Little crests stand up BEFORE
## a discharge and collapse with it, readable without judging the colour.
const UP := Vector3.UP
const GOLD := Color("ffd634")
const BLUE := Color("1665bc")
const CYAN := Color("85eaff")
const HOT := Color("fff5aa")
const WATER := [Color("174b91"), BLUE, Color("207ed2"), Color("183e77")]


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [GOLD, HOT, CYAN], "cold": [BLUE, CYAN], "emit": 1.1,
		"size": 0.054, "fill": 0.12, "climb_s": 0.11, "burn_s": 0.16, "linger_s": 0.74, "top": 0.91, "run_m": 0.46}


static func _wire(out: Array, a: Vector3, b: Vector3, t: float, width: float) -> void:
	var d := a.direction_to(b)
	var dist := a.distance_to(b)
	if dist < 0.025:
		return
	var side := d.cross(UP)
	side = Vector3.RIGHT if side.length_squared() < 0.001 else side.normalized()
	var up := side.cross(d)
	var n := clampi(ceili(dist / 0.37), 3, 40)
	var start := a
	var wave := minf(0.17, dist * 0.22)
	for i in n:
		var u := (i + 1.0) / n
		var centre := a.lerp(b, u)
		var end := centre + (side * sin(3.77 * i + t * 9.0) + up * sin(1.93 * i - t * 8.0)) * wave * sin(u * PI)
		var count := clampi(ceili(start.distance_to(end) / width), 1, 14)
		for j in count:
			var pos := start.lerp(end, float(j) / count)
			out.append(VoxelShape.cube(pos, width * 1.15, HOT if (i + j) % 5 == 1 else GOLD, 1.16))
			if i % 3 == 2 and j < 3:
				out.append(VoxelShape.cube(pos + up * (j + 1) * width, width * 0.69, CYAN, 0.65))
		start = end


static func fly(t: float, speed: float) -> Array:
	var out := []
	var reach := minf(2.42, t * speed)
	_wire(out, Vector3.ZERO, Vector3.BACK * reach, t, 0.089)
	_wire(out, Vector3.BACK * reach * 0.35, Vector3(0.32, 0.17, reach * 0.81), t, 0.055)
	for i in 26:
		var u := fposmod(i / 26.0 + t * 3.46, 1.0)
		var d := Vector3.RIGHT.rotated(Vector3.BACK, 2.4 * i)
		var at := d * (0.055 + u * 0.31) + Vector3.BACK * (u * reach) - UP * u * u * 0.37
		out.append(VoxelShape.cube(at, 0.105 - u * 0.059, BLUE if i % 4 else CYAN, 0.41, 1.0, 0.96))
	return out


static func _water(c: Node, out: Array, t: float, warning: float, spark: float) -> void:
	var steps := floori(t * 13.0)
	for key: Vector2i in c.pool.cells:
		var tile: Dictionary = c.pool.cells[key]
		var n := int(tile.n)
		var at: Vector3 = c.pool.place(key)
		var crest := sin(at.x * 7.1 + at.z * 3.53 + t * 5.7)
		var col: Color = CYAN if crest > 0.96 else WATER[n % WATER.size()]
		var peak := (0.032 + warning * 0.245) * (0.58 + 0.42 * crest)
		var tip := at + UP * (0.04 + peak)
		out.append(VoxelShape.cube(at + UP * (-0.074 + crest * 0.014 + 0.045 * spark), 0.205, col, 0.15, 1.0, 1.0))
		if n % 7 == 0 and warning > 0.0:
			for i in 3:
				out.append(VoxelShape.cube(at.lerp(tip, i / 3.0), 0.101 - i * 0.017, CYAN if i < 2 else GOLD, 0.76))
		if (n + steps) % 17 == 0 or (n % 7 == 2 and spark > 0.0):
			var d := Vector3.RIGHT.rotated(UP, n * 2.4 + t)
			for i in 4:
				var p := tip + d * (i * 0.05) + UP * sin(i * 2.0) * 0.046
				out.append(VoxelShape.cube(p, 0.047 + 0.024 * spark, GOLD if i % 3 else HOT, 0.98))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var warning := clampf(1.0 - (float(c.next_tick) - t) / float(c.cfg.warn_s), 0.0, 1.0)
	var spark := clampf(1.0 - (t - float(c.last_tick)) / 0.165, 0.0, 1.0)
	_water(c, out, t, warning, spark)
	for arc: Dictionary in c.arcs:
		var fade := clampf(1.0 - (t - float(arc.born)) / float(c.cfg.after_s), 0.0, 1.0)
		_wire(out, arc.a, arc.b, t, 0.037 + 0.058 * fade)
	if c.font.is_finite():
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 12.0)
			for j in 13:
				var u := fposmod(j / 13.0 + t * 0.82 + i * 0.29, 1.0)
				var pos: Vector3 = c.font + d * u * (1.2 + warning * 0.9) + UP * u * (1.0 - u) * (5.6 + 2.0 * warning)
				out.append(VoxelShape.cube(pos, 0.148 - u * 0.082, GOLD if j == 2 else (BLUE if i % 3 else CYAN), 0.59))
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		var rain: bool = c.spec.form == "nova"
		for j in 18:
			var u := fposmod(j / 18.0 + t * 1.22 + 0.23 * i, 1.0)
			var left := Vector3.RIGHT.rotated(UP, 2.4 * j + i)
			var pos := base + UP * (1.0 - u) * (2.89 if rain else 1.83) + left * (0.64 if rain else 0.18)
			out.append(VoxelShape.cube(pos, 0.066 if rain else 0.119, CYAN if j % 4 == 1 else BLUE, 0.49, 1.0, 0.87))
			if rain:
				out.append(VoxelShape.cube(pos + UP * 0.073, 0.049, CYAN, 0.45))
		if not rain or i % 3 == 0:
			_wire(out, base + UP * 0.09, base + UP * (0.65 + warning + spark), t + i, 0.056)
	if not c.trap.is_empty():
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
			var from: Vector3 = c.trap.at + UP * 0.056
			for j in 6:
				var pos := from + (d * j + d.cross(UP) * (j % 2)) * float(c.trap.r) * 0.134
				out.append(VoxelShape.cube(pos, 0.103, GOLD if j % 3 == 0 else BLUE, 0.73))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 5:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 5.0 + t * 1.75)
			var pos: Vector3 = c.source.torso.global_position + d * 0.35
			_wire(out, pos + UP * 0.26, pos - UP * 0.39, t + i, 0.045)
			out.append(VoxelShape.cube(pos - UP * fposmod(t + i * 0.33, 0.79), 0.098, CYAN, 0.68))
