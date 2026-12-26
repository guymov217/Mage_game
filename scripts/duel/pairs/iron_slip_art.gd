extends RefCounted
## Squared horseshoe heads with polished ends. Magnetic filings stream
## sideways across a wet floor and flare along the real wand's skid.
const UP := Vector3.UP
const SEA := Color("1658b0")
const DARK := Color("152b54")
const STEEL := Color("92abc4")
const FOAM := Color("62ebff")
const FLASH := Color("feefd4")


static func print_of() -> Dictionary:
	return {"kind":"plaster", "colors":[STEEL, SEA, FOAM], "cold":[STEEL, FOAM], "emit":0.46, "size":0.048,
		"fill":0.12, "climb_s":0.16, "burn_s":0.23, "linger_s":0.63, "top":0.83}


static func jet(t: float, speed: float) -> Array:
	var out := []
	for i in 22:
		var u := i / 22.0
		var at := Vector3.BACK * (minf(1.63, t * speed) * u)
		if i < 8:
			out.append(VoxelShape.cube(at, 0.164 - 0.07 * u, STEEL if i else FLASH, 0.49))
		for j in 4:
			var v := TAU * j / 4.0 + t * 14.0 - u * 6.4
			var d := Vector3(cos(v), sin(v), 0.0)
			out.append(VoxelShape.cube(at + d * (0.12 + 0.14 * u), 0.128 - 0.081 * u, FOAM if j == 0 else SEA, 0.48, 1.0, 0.71))
	return out


static func _shoe(out: Array, at: Vector3, side: Vector3, d: Vector3, h: float, t: float) -> void:
	for i in 11:
		var a := PI * i / 10.0
		out.append(VoxelShape.cube(at + (side * cos(a) - d * sin(a)) * h, h * 0.48, STEEL if i % 4 else DARK, 0.26))
	for sign_ in [-1.0, 1.0]:
		for j in 5:
			var p := at + side * (float(sign_) * h) + d * (j * h * 0.33)
			out.append(VoxelShape.cube(p, h * 0.51, (FOAM if sign_ < 0 else FLASH) if j > 2 else STEEL, 0.61))
		for j in 15:
			var u := fposmod(j / 15.0 + t * 0.77, 1.0)
			var p := at + side * (float(sign_) * h * cos(PI * u)) + d * (h * (1.44 + sin(PI * u)))
			out.append(VoxelShape.cube(p, h * 0.17, FLASH, 0.93))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for k: Vector2i in c.bed.cells:
		var at: Vector3 = c.bed.place(k)
		var seed_: int = c.bed.cells[k].n
		var wave := sin(at.z * 4.6 - t * 4.2 + at.x * 1.5)
		out.append(VoxelShape.cube(at - UP * (0.085 + wave * 0.012), 0.22, DARK if seed_ % 3 else SEA, 0.12, 1.0, 0.93))
		if seed_ % 4 == 0:
			out.append(VoxelShape.cube(at + side * (wave * 0.07) + UP * 0.044, 0.05, STEEL if seed_ % 7 else FOAM, 0.44))
	for i in c.posts.size():
		var p: Vector3 = c.posts[i]
		var h := 1.27 + 0.31 * sin(i * 1.6 + t * 2.0)
		if c.spec.form == "raise":
			_shoe(out, p + UP * h, side.rotated(UP, t * 3.2), UP, 0.45, t)
		else:
			_shoe(out, p + UP * h, side, -UP, 0.25, t)
		for j in 26:
			var u := fposmod(t * 0.87 + j * 0.038, 1.0)
			var offset := side * sin(t * 7.8 + j * 4.1) * 0.19
			out.append(VoxelShape.cube(p + UP * (u * h) + offset, 0.073 + 0.045 * u, FOAM if j % 4 == 0 else SEA, 0.41))
	if not c.trap.is_empty():
		_shoe(out, c.trap.at + UP * 0.063, side, d, 0.29, t)
	if not c.ray.is_empty():
		for i in 64:
			var u := fposmod(i / 64.0 + 1.23 * t, 1.0)
			var p: Vector3 = c.ray.from.lerp(c.ray.to, u)
			out.append(VoxelShape.cube(p, 0.097, STEEL if i % 3 else FOAM, 0.71))
			out.append(VoxelShape.cube(p + UP.rotated(d, u * 29.0 + t * 6.1) * 0.135, 0.12, SEA, 0.42))
	for q: Dictionary in c.tugs:
		if not q.live or not is_instance_valid(q.part):
			continue
		_shoe(out, q.goal, q.dir.cross(UP), UP, 0.13, t)
		for i in 21:
			var u := fposmod(t * 1.72 + i / 21.0, 1.0)
			var p: Vector3 = q.part.global_position.lerp(q.goal, u)
			var bend := sin(PI * u) * (0.26 if i % 2 else -0.26)
			p += q.dir.cross(UP) * bend + UP * absf(bend)
			out.append(VoxelShape.cube(p, 0.04 + u * 0.035, STEEL if i % 2 else FLASH, 0.84))
	for s: Dictionary in c.loose:
		for p: Vector3 in s.path:
			out.append(VoxelShape.cube(p + UP * 0.052, 0.082, FLASH, 1.18))
		if is_instance_valid(s.w):
			var middle: Vector3 = s.w.global_position
			for i in 15:
				var u := fposmod(i / 15.0 + t * 1.5, 1.0)
				var p := middle + side.rotated(UP, u * TAU * 1.8) * 0.21 + UP * u * 0.58
				out.append(VoxelShape.cube(p, 0.072 - 0.04 * u, FOAM, 0.9))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: String in ["L", "R"]:
			var fore: VoxelPart = c.source.arm[arm].fore
			if is_instance_valid(fore) and not fore.severed:
				_shoe(out, fore.global_position, side, UP, 0.11, t)
