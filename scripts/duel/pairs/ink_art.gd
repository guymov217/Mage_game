extends RefCounted
## A split cuttlefish mantle, curling arms and falling black nibs. No
## specular sheen on the pools. The broken aqua edge reads at distance.
const UP := Vector3.UP
const BLACK := Color("110e23")
const BLUE := Color("262049")
const SEA := Color("235da0")
const JADE := Color("4dd8e9")
const WHITE := Color("dcfbfa")
const DRY := Color("897292")


static func stain() -> Dictionary:
	return {"kind":"plaster", "colors":[BLACK, BLUE, BLACK], "cold":[BLACK, BLUE],
		"fill":0.35, "emit":0.05, "climb_s":0.11, "burn_s":0.14, "linger_s":2.3, "size":0.088, "top":0.96}


static func flight(t: float, _speed: float, scale := 1.0) -> Array:
	var out := []
	for j in 8:
		var r := sin((j + 0.5) * PI / 8.0) * 0.185
		for i in 11:
			var a := TAU * i / 11.0 + t * 5.5
			var p := Vector3(cos(a) * r, sin(a) * r, (j - 4) * 0.082)
			var band := i == 1 or i == 6
			out.append(VoxelShape.cube(p * scale, 0.119 * scale, WHITE if j == 1 else (JADE if band else SEA), 1.15 if band else 0.52))
	for i in 4:
		var a := i * TAU / 4.0 + t * 5.5
		for j in 12:
			var u := float(j) / 11.0
			var angle := a + sin(u * 5.8 - t * 9.1) * 0.54
			var p := Vector3(cos(angle), sin(angle), 0) * (0.12 + 0.23 * u) + Vector3.BACK * (0.18 + u * 0.89)
			out.append(VoxelShape.cube(p * scale, scale * (0.116 - u * 0.057), BLUE if j < 9 else JADE, 0.73))
	return out


static func _falls(out: Array, at: Vector3, side: Vector3, h: float, t: float, n: int) -> void:
	for j in 12:
		var u := fposmod(t * 1.28 + float(j) / 12.0 + n * 0.37, 1.0)
		var p := at + UP * (h * (1.0 - u * u)) + side * sin(u * 6.1 + n) * 0.054
		var bright := j == 1 or j == 7
		out.append(VoxelShape.cube(p, 0.175 + u * 0.055, JADE if bright else (BLACK if j % 3 else BLUE), 0.95 if bright else 0.08))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var side: Vector3 = c.flat_aim().cross(UP)
	for floor_ in [c.pool, c.ice]:
		for k: Vector2i in floor_.cells:
			var cell: Dictionary = floor_.cells[k]
			var spot: Vector3 = floor_.place(k)
			var seed_ := int(cell.n)
			var color := BLACK if floor_ == c.pool else BLUE
			var lit := t < float(c.exposed.get(k, -1.0))
			var arc: bool = c.sparks.has(k) and t - float(c.arc_time) < 0.26
			var ice: bool = floor_ == c.ice
			if lit or arc:
				color = WHITE if arc else SEA
			out.append(VoxelShape.cube(spot - UP * (0.014 if ice else 0.062), 0.207, color, 0.94 if lit or arc else 0.038))
			if seed_ % 3 != 0:
				continue
			if not floor_.cells.has(k + Vector2i.RIGHT) or not floor_.cells.has(k + Vector2i.DOWN) or (ice and seed_ % 4 == 1):
				out.append(VoxelShape.cube(spot + UP * (0.112 if ice else 0.048), 0.079, WHITE if ice else JADE, 0.82))
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var n := ceili(a.distance_to(b) / 0.099)
		for i in n:
			var u := float(i) / n
			var v := 18.0 * u - t * 9.0
			var centre := a.lerp(b, u) - UP * (0.14 * sin(PI * u))
			out.append(VoxelShape.cube(centre, 0.138, BLACK, 0.07))
			out.append(VoxelShape.cube(centre + (side * cos(v) + UP * sin(v)) * 0.089, 0.085, JADE if i % 3 else BLUE, 0.85))
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		for j in range(-1, 2):
			var h := float(c.cfg.fall_m) + 0.093 * sin(t * 2.6 + i * 2.0)
			_falls(out, a + side * j * 0.148, side, h, t, i * 3 + j)
			out.append(VoxelShape.cube(a + side * j * 0.14 + UP * h, 0.194, WHITE if j == 0 else SEA, 0.98))
	if c.rise.is_finite():
		for i in 7:
			var d := side.rotated(UP, i * TAU / 7.0)
			for j in 15:
				var u := fposmod(t * 1.51 + j / 15.0, 1.0)
				var p: Vector3 = c.rise + d * (0.11 + u * u * 0.69) + UP * (1.56 * sin(u * PI))
				out.append(VoxelShape.cube(p, 0.164 - 0.073 * u, JADE if j % 5 == 1 else BLACK, 0.83 if j % 5 == 1 else 0.09))
	if not c.trap.is_empty():
		for j in range(-4, 5):
			var a: Vector3 = c.trap.at + side * j * 0.075
			out.append(VoxelShape.cube(a + UP * 0.031, 0.09, BLACK, 0.03))
			out.append(VoxelShape.cube(a + c.flat_aim() * 0.055 * absf(j) + UP * 0.037, 0.08, BLUE if j else JADE, 0.52))
	for mark: Dictionary in c.faces:
		if not is_instance_valid(mark.f) or not is_instance_valid(mark.f.head) or c.home.room.mine(mark.f):
			continue
		var head: VoxelPart = mark.f.head
		for i in range(-3, 4):
			var high := (t - float(mark.born)) * 2.27 + 0.27 * i
			for j in 5:
				var p := Vector3(i * 0.046, 0.11 - fposmod(high + j * 0.12, 1.0) * 0.32, head.half_ext.z)
				out.append(VoxelShape.cube(head.to_global(p), 0.057, BLACK if j else SEA, 0.14))
	if c.coat > 0.0:
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if is_instance_valid(p) and not p.missing and not p.severed:
				for i in 8:
					var u := fposmod(i / 8.0 + t * 1.94, 1.0)
					out.append(VoxelShape.cube(p.global_position - UP * u * 0.39, 0.099 - u * 0.048, BLACK if i % 3 else JADE, 0.53))
