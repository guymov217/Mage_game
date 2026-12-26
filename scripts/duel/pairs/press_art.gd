extends RefCounted
## The palm faces up under a faceted lilac bubble. Its scalloped
## meridians draw tight against a low ceiling. No wind streaks.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const PEARL := Color("f6ecff")
const LILAC := Color("d5b7ff")
const VIOLET := Color("984cff")
const INK := Color("4e2792")
const UP := Vector3.UP


static func under(at: Vector3, d: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(d, -UP), at)


static func fist(t: float, _speed: float) -> Array:
	var out := []
	Hand.far_cubes(out, Hand.facing(Vector3.ZERO, Vector3.FORWARD), 0.41, 0.64 + 0.16 * sin(t * 8.0))
	for i in 20:
		var d := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * i / 20.0)
		out.append(VoxelShape.cube(d * 0.245 + Vector3.BACK * 0.13, 0.056, PEARL if i % 4 == 0 else LILAC, 1.2))
	return out


static func weight(_t: float, _speed: float) -> Array:
	var out := []
	Hand.far_cubes(out, Transform3D.IDENTITY, 0.49, 0.14)
	return out


static func bubble(out: Array, at: Vector3, d: Vector3, t: float, pinned: bool) -> void:
	var high := 0.79 if pinned else 0.97
	for i in 6:
		var dir := d.rotated(UP, TAU * i / 6.0 + 0.18 * sin(t * 2.7))
		for j in range(-10, 11):
			var v := float(j) / 10.0
			var rad := sqrt(maxf(0.0, 1.0 - v * v)) * 0.52
			var q := at + dir * rad + UP * v * high
			var pulse := pow(maxf(0.0, cos(v * 3.1 - t * 5.3)), 4.0)
			if i % 2 or absf(v) > 0.55 or pulse > 0.61:
				out.append(VoxelShape.cube(q, 0.045 + 0.041 * pulse, LILAC.lerp(PEARL, pulse), 0.59 + pulse))
	for i in 30:
		var dir := d.rotated(UP, TAU * i / 30.0)
		var p := at + dir * 0.415 + UP * high * 0.67
		out.append(VoxelShape.cube(p, 0.064, PEARL if i % 5 == 0 else VIOLET, 1.17))
		if i % 5 == 0:
			out.append(VoxelShape.cube(p + UP * 0.1, 0.052, PEARL, 1.51))
	Hand.far_cubes(out, under(at - UP * high * 0.65, d), 0.92, 0.11 if pinned else 0.48, 1.13)


static func _plate(out: Array, at: Vector3, half_m: float, t: float) -> void:
	var w := half_m / 7.5
	for x in range(-7, 8):
		for z in range(-7, 8):
			var rim := maxi(absi(x), absi(z))
			var step := absi(x) + absi(z)
			var p := at + Vector3(x * w, 0.0, z * w)
			var pulse := 0.5 + 0.5 * sin(t * 4.0 - step * 0.72)
			var c := INK.lerp(VIOLET, pulse * 0.64)
			if rim == 7 or step == 5 or x == 0 or z == 0:
				c = VIOLET.lerp(PEARL, pulse)
			out.append(VoxelShape.cube(p, w * 1.04, c, 0.22 + 0.44 * pulse))
			if rim == 7 and step % 3 == 0:
				out.append(VoxelShape.cube(p - UP * w * 0.94, w * 0.66, LILAC, 0.84))
	Hand.far_cubes(out, under(at - UP * 0.34, Vector3.FORWARD), 1.26, 0.24)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	for g: Dictionary in c.grips:
		if not is_instance_valid(g.f) or not is_instance_valid(g.f.torso):
			continue
		var at: Vector3 = g.f.torso.global_position
		if g.own:
			Hand.far_cubes(out, under(at - UP * 0.88, flat), 0.92, 0.17)
		else:
			bubble(out, at, flat, t, g.pinned)
		if not c.ray.is_empty():
			var a: Vector3 = c.ray.from
			var b := at - UP * 0.49
			var n := clampi(ceili(a.distance_to(b) / 0.074), 1, 244)
			for i in n:
				var u := float(i) / n
				var q := a.lerp(b, u)
				out.append(VoxelShape.cube(q, 0.083, PEARL if i % 5 == 0 else VIOLET, 1.28))
	for w: Dictionary in c.weights:
		Hand.far_cubes(out, Hand.facing(w.at, flat), 0.55, 0.55 - minf(0.48, t * 0.68))
	for item: Dictionary in c.loose:
		var loc := Vector3.INF
		if item.has("piece"):
			loc = item.piece.pos
		elif is_instance_valid(item.body):
			loc = item.body.global_position
		if loc.is_finite():
			Hand.far_cubes(out, under(loc - UP * 0.14, flat), 0.28, 0.45)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var u := 0.5 + 0.5 * sin(t * 3.8 + i * 0.74)
		Hand.far_cubes(out, under(foot + UP * (0.19 + 0.17 * u), flat), 0.68, 0.22 + 0.21 * u)
		for j in 14:
			var f := j / 14.0
			var q := foot + UP * (0.36 + f * 1.45) + flat.cross(UP) * (0.25 if j % 2 else -0.25)
			out.append(VoxelShape.cube(q, 0.044 + 0.034 * u, LILAC if j % 3 else VIOLET, 1.36))
	if is_instance_valid(c.ledge):
		_plate(out, c.ledge.global_position, float(c.cfg.step_half_m), t)
	elif c.base.is_finite():
		Hand.far_cubes(out, under(c.base + UP * 0.19, flat), 0.96, 0.32)
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.092
		Hand.far_cubes(out, under(at, flat), 0.85, 0.15)
		for i in 4:
			var d := flat.rotated(UP, TAU * i / 4.0 + PI / 4.0)
			for j in 9:
				var tip := at + d * float(c.trap.r) * 0.66
				var q := tip - d.rotated(UP, 0.75 if j % 2 else -0.75) * j * 0.054
				out.append(VoxelShape.cube(q, 0.082 - 0.004 * j, LILAC if j < 5 else VIOLET, 1.0))


static func glows(c: Node) -> Array:
	var out := []
	for g: Dictionary in c.grips:
		out.append({"at": g.at - UP * 0.26, "e": 1.85, "c": LILAC, "r": 2.17})
	if c.base.is_finite():
		out.append({"at": c.base + UP, "e": 1.72, "c": VIOLET, "r": 2.22})
	return out
