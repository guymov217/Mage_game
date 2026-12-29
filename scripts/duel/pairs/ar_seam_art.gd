extends RefCounted
const RED := [Color("530c28"), Color("ab123c"), Color("ef3553")]
const JADE := Color("12ab9d")
const MINT := Color("8bffe3")
static func pay() -> Dictionary:
	return {"kind":"plaster", "colors":[RED[2],RED[1],JADE], "cold":[RED[0],JADE], "size":0.051, "fill":0.13, "climb_s":0.12, "burn_s":0.18, "linger_s":0.31, "emit":0.46, "top":0.64}


## Two hinged jaws with pale teeth and a torn, stretched membrane.
## Axes supplied by the carrier, the actual skin or the standing loom.
static func jaws(out: Array, at: Vector3, x: Vector3, y: Vector3, gap: float, k: float) -> void:
	for sign_: float in [-1.0, 1.0]:
		for j in 15:
			var u := (j - 7) / 7.0
			var arc := 1.0 - u * u
			var a := at + y * (k * u * 0.48)
			var lip := a + x * (sign_ * k * (0.032 + gap * arc))
			out.append(VoxelShape.cube(lip, k * (0.066 + 0.029 * arc), RED[(j + 1) % 3], 0.32, 1.0, 0.91))
			if j % 4 == 2:
				for i in 3:
					out.append(VoxelShape.cube(lip + x * (k * sign_ * (0.047 + i * 0.042)), k * 0.052, MINT if i == 0 else JADE, 0.79))
			if absf(u) < 0.75:
				out.append(VoxelShape.cube(lip + x * sign_ * k * 0.17, k * 0.077, JADE, 0.51))
		for j in 3:
			var from := at + y * ((j - 1) * k * 0.19)
			for i in 4:
				var v := i / 4.0
				out.append(VoxelShape.cube(from + x * k * sign_ * gap * v + y * k * (1.0 - v) * 0.042, k * 0.037, RED[2], 0.61))


static func dart(t: float, _speed: float) -> Array:
	var out := []
	var side := Vector3.RIGHT.rotated(Vector3.BACK, 0.43 * sin(t * 4.0))
	for i in 18:
		var u := i / 17.0
		var a := Vector3.BACK * (u * 1.39 - 0.47)
		out.append(VoxelShape.cube(a, 0.065 + 0.11 * sin(PI * sqrt(u)), RED[i % 3], 0.38, 1.0, 0.93))
		for s: float in [-1.0, 1.0]:
			var wing := a + side * s * (sin(u * PI) * 0.16 + u * u * 0.28)
			out.append(VoxelShape.cube(wing, 0.085, JADE if i > 6 else RED[1], 0.6))
			if i in [9, 13, 17]:
				out.append(VoxelShape.cube(wing - side * s * 0.075, 0.068, MINT, 0.91))
	return out


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var d: Vector3 = c.flat_aim()
	var x := d.cross(Vector3.UP)
	var up := Vector3.UP
	var fold := smoothstep(0.0, float(c.cfg.arm_s), t)
	for i: int in c.line.size():
		var q: Dictionary = c.line[i]
		if q.post:
			for j in 5:
				var axis := d.rotated(up, j * TAU / 5.0)
				jaws(out, q.at + up * (0.12 + fold * 0.89) + axis * fold * 0.82, axis.cross(up), (up + axis * 0.59).normalized(), 0.18 * fold, 1.8)
		else:
			var h := (1.26 + 0.66 * (i % 2) + 0.11 * sin(3.0 * t + i)) * (0.16 + 0.84 * fold)
			var centre: Vector3 = q.at + up * (0.08 + h * 0.5)
			jaws(out, centre, x, up, 0.04 + fold * 0.12, h)
			for j in 5:
				out.append(VoxelShape.cube(centre + up * (h * 0.5 + j * 0.075), 0.13 - j * 0.015, MINT if j == 4 else JADE, 0.74))
	if not c.trap.is_empty():
		for j in 3:
			jaws(out, c.trap.at + up * 0.055 + x * (j - 1) * 0.6, x, d, 0.09 + 0.06 * fold, 1.15 if j != 1 else 1.96)
	if c.coat > 0.0:
		for side: String in ["L","R"]:
			var p: VoxelPart = c.source.arm[side].fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				jaws(out, p.global_position, p.global_basis.x, p.global_basis.y, 0.16, 0.72)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var length := a.distance_to(c.jet.to)
		for i in range(3, ceili(length / 0.085)):
			var u := i * 0.085
			var centre: Vector3 = a + c.jet.dir * u
			for s: float in [-1.0, 1.0]:
				var lip := centre + s * x * (0.1 + 0.076 * sin(4.0 * u - 9.0 * t))
				out.append(VoxelShape.cube(lip, 0.094, JADE if i % 6 == 0 else RED[i % 3], 0.5))
	for q: Dictionary in c.flashes:
		var u := clampf((t - q.born) / 0.44, 0.0, 1.0)
		for j in (7 if q.cone else 16):
			var axis: Vector3 = q.dir.rotated(up, (j - 3) * deg_to_rad(c.cfg.half_deg) / 3.0 if q.cone else j * TAU / 16.0)
			jaws(out, q.at + axis * q.r * sqrt(u), axis.cross(up), up, u * 0.27, 1.18 - u)
	for q: Dictionary in c.lips.values() + c.stitches:
		if not is_instance_valid(q.p):
			continue
		var normal: Vector3 = q.p.global_basis * q.normal if q.has("normal") else -d
		var y := up.slide(normal).normalized()
		if y.is_zero_approx():
			y = x.slide(normal).normalized()
		var u := smoothstep(0.0, 0.24, t - q.born)
		var opening := 1.0 - u if c.reverse or q.get("closing",false) else u
		var fade := 1.0 - smoothstep(0.72, 1.0, (t - q.born) / (float(c.cfg.flow_s) if q.has("rank") else 0.65))
		var point: Vector3 = q.anchor.at() if q.has("anchor") else q.p.to_global(q.lp)
		jaws(out, point + normal * 0.09, y.cross(normal), y, 0.25 * opening, 0.89 * fade)
