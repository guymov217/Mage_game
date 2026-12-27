extends RefCounted
## A split basalt geode, milky quartz lining and a suspended star.
## The ridged base moves with the actual stone. A pillar is an open
## stack of tessellated shards, leaving the lamp visible through it.
const UP := Vector3.UP
const GOLD := Color("ffbd54")
const CORE := Color("fff6ce")
const ROCK := [Color("433137"), Color("724b3b"), Color("aa734f"), Color("daaa6e")]


static func dust() -> Dictionary:
	return {"kind": "plaster", "colors": ROCK, "cold": [ROCK[1], ROCK[0]], "emit": 0.11,
		"size": 0.067, "fill": 0.126, "climb_s": 0.24, "burn_s": 0.41, "linger_s": 0.59,
		"top": 0.87, "run_m": 0.16, "sheen": 0.34}


static func _geode(out: Array, at: Vector3, turn: Basis, k: float) -> void:
	for x in range(-2, 3):
		for y in range(-2, 3):
			for z in range(-2, 3):
				var q := Vector3(x, y, z)
				var d := q.length_squared()
				if d > 6.75 or d < 1.1:
					continue
				var crack := (x == 0 and y >= 0) or y == z - 1
				var col: Color = ROCK[posmod(x + 2 * y - z, 4)] if not crack else CORE
				out.append(VoxelShape.cube(at + turn * q * 0.081 * k, 0.088 * k, col, 0.81 if crack else 0.02))
	out.append(VoxelShape.cube(at, 0.188 * k, GOLD, 0.96))


static func flight(t: float, _speed: float) -> Array:
	var out := []
	_geode(out, Vector3.ZERO, Basis(Vector3(1, 0.3, 0.17).normalized(), t * 5.7), 1.38)
	return out


static func _star(out: Array, at: Vector3, scale_: float, turn: float) -> void:
	out.append(VoxelShape.cube(at, 0.152 * scale_, CORE, 0.89))
	for j in 8:
		var dir := Vector3.FORWARD.rotated(UP, PI * (j % 2) * 0.5 + turn)
		dir = (dir * cos(j * PI / 4) + UP * sin(j * PI / 4)).normalized()
		for n in 5:
			var p := at + dir * (0.088 + 0.071 * n) * scale_
			out.append(VoxelShape.cube(p, (0.122 - 0.018 * n) * scale_, CORE if n < 3 else GOLD, 0.91))


static func paint(c: Node, out: Array) -> void:
	var quiet := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t: float = 0.0 if quiet else c.age
	for e: Dictionary in c.lamps:
		if not is_instance_valid(e.b):
			continue
		var base: Vector3 = e.b.global_position
		_geode(out, base, e.b.global_transform.basis, 1.02)
		if float(e.h) > 0.0:
			var levels := ceili(float(e.h) / 0.145)
			for j in levels:
				var r := 0.195 + 0.049 * cos(j * 0.93)
				for i in 5:
					var axis := Vector3.FORWARD.rotated(UP, TAU * i / 5.0 + j * 0.26)
					var at := base + UP * 0.143 * j + r * axis
					out.append(VoxelShape.cube(at, 0.17, ROCK[(j + i) % 4], 0.08))
				out.append(VoxelShape.cube(base + UP * 0.143 * j, 0.123, GOLD, 0.72))
		_star(out, e.at + UP * 0.116, 0.75 if float(e.h) < 0.1 else 1.22, t * 0.41)
	for e: Dictionary in c.stars:
		var u := clampf(float(c.age - e.born) / 0.39, 0.0, 1.0)
		_star(out, e.at, (1.25 if quiet else 2.15) * (1.0 - 0.77 * u), 0.41)
	for f in c.lit.values():
		if not is_instance_valid(f) or not is_instance_valid(f.torso):
			continue
		var at: Vector3 = f.torso.global_position + UP * 0.91
		for i in 5:
			var axis := Vector3.FORWARD.rotated(UP, TAU * i / 5.0)
			out.append(VoxelShape.cube(at + axis * 0.234, 0.063, CORE, 0.48))
	if not c.trap.is_empty():
		for i in 6:
			var axis := Vector3.FORWARD.rotated(UP, TAU * i / 6.0)
			for j in 7:
				var p: Vector3 = c.trap.at + axis * (0.24 + 0.12 * j) + UP * 0.074
				out.append(VoxelShape.cube(p, 0.136, ROCK[(i + j) % 4] if j != 3 else GOLD, 0.11))
		_geode(out, c.trap.at + UP * 0.155, Basis.IDENTITY, 0.82)
	if not c.jet.is_empty():
		var n := clampi(ceili(c.jet.from.distance_to(c.jet.to) * 8.0), 5, 144)
		for i in n:
			var p: Vector3 = c.jet.from.lerp(c.jet.to, float(i) / n)
			out.append(VoxelShape.cube(p, 0.142, GOLD if i % 3 == 0 else ROCK[i % 4], 0.33))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			if is_instance_valid(arm.fore) and not arm.fore.missing and not arm.fore.severed:
				_geode(out, arm.fore.global_position, arm.fore.global_transform.basis, 0.65)
