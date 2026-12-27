extends RefCounted
## Ribbed fan palm. A bent stem returns slowly, then snaps forward
## and sends a comb of mint streaks along the actual working sector.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const DEEP := Color("16504c")
const GREEN := Color("148969")
const MINT := Color("44e8ae")
const RIB := Color("d0ed81")
const WIND := Color("c9fff6")
const LEAVES := [DEEP, GREEN, MINT, RIB]
const ASH := [Color("f58736"), Color("d35b3c"), Color("564039")]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[MINT, GREEN, WIND], "cold":[DEEP, RIB], "size":0.052,
		"fill":0.11, "climb_s":0.13, "burn_s":0.13, "linger_s":0.31, "emit":0.49, "top":0.91}


static func ball(t: float, speed: float) -> Array:
	var out := []
	for i in 9:
		var u := float(i) / 8.0
		var at := Vector3.BACK * (u - 0.5) * 0.58
		var wide := 0.032 + sin(PI * u) * 0.153
		out.append(VoxelShape.cube(at, wide * 1.55, DEEP, 0.07))
		for j in 5:
			var v := Vector3.RIGHT.rotated(Vector3.BACK, j * TAU / 5.0 + u * 1.28 + t * minf(speed * 0.55, 7.4))
			out.append(VoxelShape.cube(at + v * wide, 0.081, MINT if j % 2 else GREEN, 0.41))
			if i == 5:
				var end := at + v * (wide + 0.18) + Vector3.BACK * 0.33
				Draw.line(out, at + v * wide, end, 0.064, RIB, 0.43)
				out.append(VoxelShape.cube(end, 0.077, WIND, 0.84))
	return out


static func _palm(c: Node, out: Array, q: Dictionary, calm: bool) -> void:
	var speed := 0.46 if calm else 1.0
	var t := (float(c.age) - float(q.born)) * speed
	var stage := clampf((float(c.age) - float(q.born)) / maxf(0.22, float(q.arm) - float(q.born)), 0.12, 1.0)
	var fold := clampf((float(q.end) - float(c.age)) * 3.3, 0.1, 1.0)
	var k := float(q.k) * stage * fold
	var stroke := sin(t * 7.1 + 0.47 * float(q.n)) * (0.22 if calm else 0.42)
	var d: Vector3 = q.dir
	var side := d.cross(UP).normalized()
	var a: Vector3 = q.at
	var base := a.lerp(q.eye, stage * 0.81) + d * k * stroke * 0.25
	var mid := a.lerp(base, 0.55) - d * k * 0.13
	var stem := maxf(0.044, 0.097 * k)
	Draw.line(out, a, mid, stem, DEEP)
	Draw.line(out, mid, base, stem, GREEN, 0.13)
	var cape: bool = q.kind == "cape"
	var tall: bool = q.kind == "palm"
	var half := 5 if tall else (2 if cape else 3)
	var span := (1.16 if tall else (0.39 if cape else 0.72)) * k
	var axis := (UP + d * stroke).normalized()
	for j in range(-half, half + 1):
		var u := float(j) / half
		var dir := (axis * cos(u * 1.36) + side * sin(u * 1.36)).normalized()
		var length := span * (1.18 - 0.39 * absf(u))
		var n := 8 if tall else 5
		for i in n:
			var v := float(i + 1) / n
			var tip := base + dir * v * length + d * k * (0.18 * sin(PI * v) - 0.034 * absf(u))
			var w := maxf(0.031, length / n * (0.82 + 0.33 * sin(v * PI)))
			var col := RIB if j == 0 else (MINT if i == n - 1 else GREEN if j % 2 == 0 else DEEP)
			out.append(VoxelShape.cube(tip, w, col, 0.36 if i == n - 1 or j == 0 else 0.13))
			if i > 0 and i < n - 1 and j != 0:
				out.append(VoxelShape.cube(tip + side * w * 0.68 * signf(u), w * 0.91, GREEN if j % 2 else MINT, 0.19))
	if c.age < q.arm or stage < 0.48:
		return
	# Keep the path of the leaves and the fine gusts consistent with
	# the world, including a wall placed after the fan was born.
	for path: Dictionary in q.paths:
		var u := fposmod(t * 1.35 + float(path.offset), 1.0)
		var reaches := float(path.run)
		if reaches < 0.31:
			continue
		var pos: Vector3 = q.eye + path.dir * u * reaches
		pos += UP * (0.17 * sin(PI * u + float(path.offset) * TAU))
		for i in 4:
			var p: Vector3 = pos - path.dir * minf(u * reaches, i * 0.102)
			out.append(VoxelShape.cube(p, 0.069 - i * 0.009, WIND if i < 2 else MINT, 0.61 - 0.119 * i))


static func draw(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	for q: Dictionary in c.leaves:
		_palm(c, out, q, calm)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var side := (c.jet.dir as Vector3).cross(UP).normalized()
		var n := clampi(ceili(a.distance_to(b) / 0.09), 1, 162)
		for i in n:
			var u := float(i) / n
			var v := sin(u * 19.0 + float(c.age) * (3.0 if calm else 7.62)) * sin(u * PI)
			var p := a.lerp(b, u) + side * 0.17 * v
			out.append(VoxelShape.cube(p, 0.088, RIB if i % 5 == 0 else MINT, 0.58))
			if i % 7 == 0:
				Draw.line(out, p, p + side * 0.24 * (1.0 if i % 2 else -1.0), 0.059, GREEN, 0.24)
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.059
		var dir: Vector3 = c.flat_aim()
		var side := dir.cross(UP).normalized()
		for i in range(-3, 4):
			var tip := at + dir.rotated(UP, 0.44 * i) * (0.83 - 0.04 * absf(i))
			Draw.line(out, at, tip, 0.069, GREEN if i % 2 else MINT, 0.36)
			if c.age >= c.trap.arm:
				Draw.line(out, tip, tip + side * signf(float(i)) * 0.12 + UP * 0.17, 0.069, RIB, 0.62)
