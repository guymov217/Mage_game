extends RefCounted
const UP := Vector3.UP
const INK := Color("a51d4a")
const FLECK := Color("ef5f8e")
const PINK := Color("ff96b6")
const WATER := Color("67d4f7")
const FOAM := Color("dbf7fc")
const MIX := [INK, FLECK, PINK, WATER]
const ARC := Color("fff285")


## Bent shafts of pink material inside a clear blue lip. The droplets at
## the back flare out, then break off instead of following a rigid arrow.
static func dart(t: float, speed: float) -> Array:
	var out := []
	var long := minf(1.14, 0.22 + t * speed)
	for i in 17:
		var u := i / 16.0
		var bend := u * u * sin(t * 13.0 - u * 6.0)
		var mid := Vector3(bend * 0.14, -0.13 * u * u, u * long - 0.29)
		var r := 0.035 + minf(0.105, 0.42 * u) * (1.0 - u * 0.77)
		out.append(VoxelShape.cube(mid, 1.64 * r, INK if i % 3 else FLECK, 0.15, 0.74, 0.9))
		for j in 3:
			var a := t * 8.5 + u * 4.0 + TAU * j / 3.0
			var offset := Vector3(cos(a), sin(a), 0) * (r + u * u * 0.077)
			out.append(VoxelShape.cube(mid + offset, r * 0.82, WATER if j == 2 else PINK, 0.26, 0.8, 1.0))
	out.append(VoxelShape.cube(Vector3.FORWARD * 0.34, 0.068, FOAM, 0.68))
	return out


static func _jet(out: Array, a: Vector3, b: Vector3, t: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.078), 2, 200)
	var way := a.direction_to(b)
	var side := way.cross(UP).normalized() if absf(way.y) < 0.9 else Vector3.RIGHT
	for i in n:
		var u := i / float(n - 1)
		var phase := u * 9.0 - t * 8.0
		var p := a.lerp(b, u)
		out.append(VoxelShape.cube(p, 0.093, PINK if i % 4 else INK, 0.29, 0.54, 0.8))
		var rim := side.rotated(way, phase) * 0.068 if not way.is_zero_approx() else side
		out.append(VoxelShape.cube(p + rim, 0.061, WATER, 0.25, 0.7, 1.0))
		if (i - floori(t * 22)) % 6 == 0:
			out.append(VoxelShape.cube(p - UP * (0.21 + 0.21 * sin(phase)), 0.053, FLECK, 0.15))


static func _floor(c: Node3D, out: Array) -> void:
	var pool = c.pool
	var t := float(c.age)
	for k: Vector2i in pool.cells:
		var cell: Dictionary = pool.cells[k]
		var p: Vector3 = pool.place(k)
		var wave := sin(t * 4.2 + k.x * 0.29 + sin(k.y * 0.41))
		var tone := 0.52 + 0.23 * wave + float(int(cell.n) % 7) * 0.034
		var color := INK.lerp(FLECK, tone)
		var edge: bool = not pool.cells.has(k + Vector2i.RIGHT) or not pool.cells.has(k + Vector2i.UP)
		if float(cell.t) < 0.16 or edge:
			color = color.lerp(WATER, 0.68)
		var thickness := float(pool.CELL) * 1.01
		out.append(VoxelShape.cube(p - UP * (thickness * 0.5 - 0.012 - 0.004 * wave), thickness, color, 0.11, 0.88, 0.96))
		if pool.arc.has(k) and (int(cell.n) + floori(t * 12.0)) % 6 == 0:
			out.append(VoxelShape.cube(p + UP * 0.074, 0.062, ARC, 2.0))
		elif edge and int(cell.n) % 5 == 0:
			out.append(VoxelShape.cube(p + UP * 0.034, 0.046, FOAM, 0.28, 0.74, 1.0))


static func paint(c: Node3D, out: Array) -> void:
	var time := float(c.age)
	_floor(c, out)
	if not c.jet.is_empty():
		_jet(out, c.jet.from, c.jet.to, time)
	for s: Dictionary in c.sprays:
		var u := (time - float(s.born)) / 0.43
		for i in 23:
			var way: Vector3 = s.axis.rotated(UP, float(s.half) * (2.0 * i / 22.0 - 1.0))
			var tip: Vector3 = s.at + way * (float(s.r) * u)
			tip += UP * sin(PI * u) * (0.31 + 0.24 * (i % 4))
			out.append(VoxelShape.cube(tip, 0.135 - 0.081 * u, MIX[i % 4], 0.28, 0.8, 0.97))
			out.append(VoxelShape.cube(tip - way * 0.13, 0.07, WATER, 0.18))
	for post: Dictionary in c.curtain:
		var phase := float(post.id) * 0.52
		var right: Vector3 = c.flat_aim().cross(UP)
		for j in 2:
			for i in 15:
				var u := fposmod(i / 15.0 - time * 0.97 + phase * 0.33 + j * 0.12, 1.0)
				var p: Vector3 = post.at + UP * u * float(c.cfg.curtain_h)
				p += right * (0.23 * j + 0.049 * sin(phase + u * 4.1 + time * 3.0))
				out.append(VoxelShape.cube(p, 0.143 if j == 0 else 0.086, MIX[(i + 2 * j) % 4], 0.12, 0.7, 1.0))
	if c.spring.is_finite():
		for i in 5:
			var a := TAU * i / 5.0
			for j in 19:
				var u := fposmod(j / 19.0 + time * 0.93, 1.0)
				var p: Vector3 = c.spring + UP * (4.0 * u * (1.0 - u) * float(c.cfg.pipe_h))
				p += Vector3(cos(a), 0, sin(a)) * u * u * float(c.cfg.pipe_m) * 0.9
				out.append(VoxelShape.cube(p, 0.19 - u * 0.1, MIX[(i + j / 5) % 4], 0.19, 0.86, 1.0))
	if not c.trap.is_empty():
		for i in 3:
			for j in 7:
				var axis := Vector3.RIGHT.rotated(UP, TAU * i / 3.0 + 0.19 * j)
				var p: Vector3 = c.trap.at + axis * j * 0.091 + UP * 0.045
				out.append(VoxelShape.cube(p, 0.114 - j * 0.008, MIX[(j + i) % 4], 0.21, 0.85, 1.0))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for p: VoxelPart in c.source.parts:
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			for i in 4:
				var u := fposmod(i * 0.25 - time * 0.71, 1.0)
				var local := Vector3(p.half_ext.x * (1 if i % 2 else -1), p.half_ext.y * (2.0 * u - 1.0), 0)
				out.append(VoxelShape.cube(p.to_global(local), 0.076, MIX[i], 0.21, 0.78, 1.0))
