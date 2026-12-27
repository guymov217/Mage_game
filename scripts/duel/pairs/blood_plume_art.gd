extends RefCounted
## Long, thin twin threads follow a wound. Little dark drops travel up
## one side, the glowing filament rises and fans above the other.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const COAL := Color("471b31")
const RED := Color("d81942")
const HOT := Color("ff5422")
const GOLD := Color("ffc242")
const PINK := Color("ff8a97")
const FLAME := [Color("ffe88a"), GOLD, HOT, RED]
const PULSE := [PINK, RED, HOT]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[RED, HOT, GOLD], "cold":[COAL, RED], "size":0.058, "fill":0.11,
		"climb_s":0.1, "burn_s":0.21, "linger_s":0.36, "emit":0.69, "top":0.82}


static func ball(t: float, _speed: float) -> Array:
	var out := [VoxelShape.cube(Vector3.ZERO, 0.29, RED, 0.41)]
	for j in 5:
		var side := Vector3.RIGHT.rotated(Vector3.BACK, j * TAU / 5.0 + t * 5.1)
		for i in 10:
			var u := i / 9.0
			var p := side.rotated(Vector3.BACK, u * 2.7) * (0.109 + 0.096 * sin(PI * u))
			p += Vector3.BACK * (u * (0.88 + 0.12 * cos(j + t * 5.3)) - 0.12)
			out.append(VoxelShape.cube(p, 0.13 - 0.077 * u, FLAME[clampi(1 + floori(u * 3.0), 1, 3)], 0.86 - u * 0.55))
		out.append(VoxelShape.cube(side * 0.21 + Vector3.BACK * 0.86, 0.066, PINK, 0.73))
	return out


static func plumes(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	for q: Dictionary in c.marks:
		if not is_instance_valid(q.p) or not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var a: Vector3 = q.p.global_position
		var crown: Vector3 = q.f.torso.global_position + UP * float(c.cfg.plume_m)
		var age := float(c.age) - float(q.start)
		var t := age * (1.3 if calm else 3.56)
		var rise := clampf(age * 3.62, 0.04, 1.0)
		var count := 35 if q.stream else 28
		for i in count:
			var u := (i + fposmod(t * 3.8, 1.0)) / count
			var s := rise * u
			var dir := Vector3.RIGHT.rotated(UP, s * 11.0 - t)
			var curl := sin(s * TAU * 1.34 - t * 0.7)
			var stem := a.lerp(crown, s) + dir * (0.08 + 0.086 * s) + Vector3.BACK * s * 0.19 * curl
			var w := 0.086 + 0.036 * sin(s * 4.8 + t)
			out.append(VoxelShape.cube(stem, w, RED if i % 4 else PINK, 0.62))
			if i % 2 == 1:
				var width := 0.12 + s * s * 0.17
				out.append(VoxelShape.cube(stem - dir * width, 0.061 + s * 0.021, HOT if i % 3 else PINK, 0.45))
		for j in 4:
			var u := fposmod(t * 0.36 + j * 0.25, 1.0) * rise
			var p := a.lerp(crown, u) + Vector3.RIGHT.rotated(UP, t + j * 1.59) * 0.21
			out.append(VoxelShape.cube(p, 0.078, GOLD, 0.91))


static func _pillar(out: Array, at: Vector3, t: float, post: bool, k: float) -> void:
	var tall := (2.29 if post else 1.45) * k
	var base := at + UP * 0.069
	Draw.line(out, base, base + UP * tall * 0.78, 0.165, COAL)
	for j in 3:
		for i in 12:
			var u := i / 11.0
			var dir := Vector3.RIGHT.rotated(UP, u * 4.85 - t * 0.39 + j * TAU / 3)
			var p := base + dir * (0.21 + 0.13 * cos(u * TAU)) + UP * u * tall
			out.append(VoxelShape.cube(p, 0.13 + 0.04 * u, HOT if i % 4 == 0 else RED, 0.42))
			if i == 11:
				Draw.flame(out, p, 0.14 * k, t + j)
	if post:
		for j in 7:
			var dir := Vector3.RIGHT.rotated(UP, j * TAU / 7)
			var p := base + dir * 0.34
			Draw.line(out, p, base + dir * 1.63, 0.087, RED, 0.34)
			Draw.flame(out, base + dir * 1.72, 0.086 * k, t + j)


static func draw(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.73 if calm else 6.4)
	for q: Dictionary in c.line:
		_pillar(out, q.at, t + (q.at as Vector3).z, q.post, clampf(c.age / float(c.cfg.arm_s), 0.19, 1.0))
	for q: Dictionary in c.flashes:
		var u := (float(c.age) - float(q.born)) / 0.44
		var half := deg_to_rad(float(c.cfg.half_deg)) if q.cone else PI
		var count := 9 if q.cone else 17
		for i in count:
			var dir := (q.dir as Vector3).rotated(UP, lerpf(-half, half, float(i) / (count - 1 if q.cone else count)))
			var p: Vector3 = q.at + dir * float(q.r) * sqrt(u)
			var tip := p + UP * (0.43 * sin(u * PI) + 0.16 * cos(i))
			Draw.line(out, p - dir * 0.42, tip, 0.087, RED, 0.48)
			Draw.flame(out, tip, maxf(0.017, 0.138 * (1.0 - u)), t + i)
	if not c.trap.is_empty():
		var p: Vector3 = c.trap.at + UP * 0.057
		for i in 4:
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 4)
			var a := p + dir * 0.84
			Draw.line(out, p + dir * 0.18, a, 0.091, RED, 0.57)
			Draw.line(out, a, a - dir * 0.21 + dir.cross(UP) * 0.37, 0.091, GOLD, 0.43)
			if c.age >= c.trap.arm:
				Draw.flame(out, a, 0.065, t + i)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var d: Vector3 = c.jet.dir
		var side := d.cross(UP).normalized()
		var n := clampi(ceili(a.distance_to(b) / 0.081), 1, 187)
		for i in n:
			var u := float(i) / n
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.087, RED, 0.8))
			if i % 3 == 0:
				out.append(VoxelShape.cube(p + side.rotated(d, u * 29.0 - t) * 0.11, 0.078, GOLD, 0.84))
		Draw.flame(out, b, 0.134, t)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 11:
			var side := Vector3.RIGHT.rotated(UP, i * TAU / 11)
			var p: Vector3 = c.source.torso.to_global(side * 0.30 - UP * 0.21)
			Draw.line(out, p - UP * 0.15, p + side * 0.05 + UP * 0.19, 0.061, RED, 0.37)
			if i % 2:
				Draw.flame(out, p, 0.072, t + i)
