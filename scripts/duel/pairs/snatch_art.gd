extends RefCounted
## Upright, faceted portals with two offset jaws. Finger segments pass
## through the far face, then curl around the actual forearm or ankle.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const FOAM := Color("9efffb")
const TEAL := Color("11ded8")
const POOL := Color("0b6574")
const INK := Color("102843")
const WAKE := [TEAL, FOAM, POOL, Hand.MAIN, Hand.RIM]


static func imprint() -> Dictionary:
	return {"kind": "plaster", "colors": [POOL, TEAL, Hand.DEEP, Hand.RIM], "size": 0.055,
		"emit": 0.41, "fill": 0.15, "climb_s": 0.14, "burn_s": 0.34, "linger_s": 1.18, "top": 0.87}


static func _rim(out: Array, at: Vector3, normal: Vector3, size: float, t: float, open: float) -> void:
	var frame := Hand.facing(at, normal)
	for i in 48:
		var a := i * TAU / 48
		var x := sin(a)
		var y := cos(a)
		var corner := maxf(absf(x), absf(y))
		var spoke := Vector3(x * 0.78, y, 0) * size * lerpf(1.0, 1.0 / corner, 0.33)
		var r := size * 0.134
		var edge := i % 12 == 0
		var color := FOAM if edge else (TEAL if i % 4 else POOL)
		out.append(VoxelShape.cube(frame * spoke, r * (1.35 if edge else 1.0), color, 0.68))
		if i % 12 < 9:
			var depth := Vector3.BACK * size * (0.19 - 0.12 * open)
			out.append(VoxelShape.cube(frame * (spoke * 0.83 + depth), r * 0.82, INK, 0.12))
		var moving := fposmod(t * 22.0 + i, 12.0)
		if moving < 5.0:
			var streak := spoke * 1.13 - Vector3.BACK * (moving * 0.021)
			out.append(VoxelShape.cube(frame * streak, r * 0.74, FOAM if moving < 1.1 else POOL, 0.76))
	for side in [-1.0, 1.0]:
		for i in 6:
			var jaw := Vector3((0.96 + (1.0 - open) * 0.08) * side, (i - 2.5) * 0.132, -0.04 * i)
			out.append(VoxelShape.cube(frame * (jaw * size), size * 0.147, POOL if i % 3 else FOAM, 0.53))


static func _reach(out: Array, a: Vector3, b: Vector3, time: float) -> void:
	if a.distance_squared_to(b) < 0.018:
		return
	var basis := Hand.facing(a, a.direction_to(b)).basis
	var count := clampi(ceili(a.distance_to(b) / 0.09), 4, 52)
	for i in count:
		var k := i / float(count)
		var r := 0.085 + 0.054 * sin(PI * k)
		for j in 3:
			var turn := k * 4.3 + time * 5.0 + j * TAU / 3.0
			var p := a.lerp(b, k) + basis * Vector3(cos(turn), sin(turn), 0) * r
			var flash := fposmod(2.0 * time - k, 1.0) < 0.18
			out.append(VoxelShape.cube(p, 0.086, Hand.RIM if flash else Hand.DEEP, 0.92 if flash else 0.52))


static func _hand(c: Node3D, out: Array, g: Dictionary, time: float) -> void:
	var mouth: Vector3 = g.exit
	var u := smoothstep(0.0, float(c.warning), time)
	var size := 0.69 if c.spec.form in ["nova", "wall"] else 0.88
	_rim(out, mouth, g.dir, size, time, u)
	var p: VoxelPart = g.part
	var where: Vector3
	if is_instance_valid(p) and not p.severed and not p.missing:
		where = p.global_position
		var curled := smoothstep(float(c.warning), float(c.warning) + 0.12, time)
		var grip := Hand.round_limb(where, p.global_basis.y, mouth - where, 0.089, 0.51)
		Hand.cubes(out, grip, 0.51, 0.22 + 0.76 * curled, 0.89)
		for i in 4:
			var stripe := where + p.global_basis.y * (i - 1.5) * 0.062 + grip.basis.y * 0.095
			out.append(VoxelShape.cube(stripe, 0.068, Hand.RIM, 0.81))
	else:
		where = mouth + (g.dir as Vector3) * (u * 0.67 - 0.13)
		var pose := Hand.facing(where, g.dir)
		pose.basis = pose.basis.rotated(g.dir, 0.22 + sin(time * 3.6) * 0.11)
		Hand.far_cubes(out, pose, size * 0.83, 0.18 + 0.33 * u, 0.95)
	_reach(out, mouth, where, time)


static func paint(c: Node3D, out: Array) -> void:
	var time: float = c.age
	if not c.gates.is_empty() or not c.jet.is_empty():
		_rim(out, c.entry + c.forward * 0.36, c.forward, 0.49, time, 1.0)
	for g: Dictionary in c.gates:
		_hand(c, out, g, time - float(g.born))
		if g.dir != UP:
			# A fan of floor marks points back to the face that attacks.
			var line: Vector3 = (g.exit - g.spot).slide(UP)
			for i in 11:
				var u := fposmod(i / 11.0 + time * 0.93, 1.0)
				var at: Vector3 = g.spot + line * u + UP * 0.045
				out.append(VoxelShape.cube(at, 0.067, POOL if i % 2 else TEAL, 0.55))
	if not c.trap.is_empty():
		_rim(out, c.trap.at + UP * 0.043, UP, 0.76, time, 0.22)
		Hand.far_cubes(out, Hand.facing(c.trap.at + UP * 0.11, c.forward), 0.36, 0.54)
	if not c.jet.is_empty():
		_reach(out, c.jet.from, c.jet.to, time)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in [0, 1]:
			var way := Vector3.RIGHT.rotated(UP, i * PI + time * 2.1)
			var p: Vector3 = c.source.torso.global_position + way * 0.56
			_rim(out, p, way, 0.29, time, 0.84)
			Hand.far_cubes(out, Hand.facing(p, way), 0.31, 0.31)
	if is_instance_valid(c._stone):
		var unit := float(c.cfg.cover_m) / 6.0
		for i in 6:
			for j in 5:
				for k in 4:
					if i in [0, 5] or j in [0, 4] or k in [0, 3]:
						var p := (Vector3(i, j, k) - Vector3(2.5, 2.0, 1.5)) * unit
						var edge := j == 4 and (i + k) % 3 == 0
						out.append(VoxelShape.cube(c._stone.to_global(p), unit, TEAL if edge else INK.lerp(POOL, (i + j) * 0.047), 0.46 if edge else 0.0))
