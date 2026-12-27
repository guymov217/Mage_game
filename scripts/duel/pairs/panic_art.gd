extends RefCounted
## A burning straw scarecrow opens both arms. Two pink, crossed arrows
## blink over a frightened head. Once the spell breaks only fire remains.
const Lens := preload("res://scripts/duel/pairs/psychic_lens.gd")
const Sight := preload("res://scripts/duel/pairs/psychic_sight.gd")
const FIRE := Color("ff7727")
const SILK := Color("ff73c9")
const COAL := Color("6c2530")
const HONEY := Color("fff493")
const UP := Vector3.UP


static func _torch(out: Array, a: Vector3, rise: Vector3, height: float, t: float, n := 22) -> void:
	var b := SolidPieces.basis_fwd(rise)
	for i in n:
		var u := fposmod(i / float(n) + t * 1.89, 1.0)
		var d := b.x.rotated(rise, 2.399 * i)
		var p := a + height * (rise * u + (d * 0.24 + b.x * sin(t * 9.32 - u * 4.2) * 0.14) * (1.0 - u))
		var side := height * (0.224 - u * 0.16)
		out.append(VoxelShape.cube(p, side, FIRE if i % 3 else COAL, 1.32 - u))
		if i % 2 == 0:
			out.append(VoxelShape.cube(a.lerp(p, 0.53), side, HONEY, 1.69))
		else:
			out.append(VoxelShape.cube(p + d * height * u * 0.41, side * 0.47, SILK, 1.52))


static func flight(t: float, _speed: float) -> Array:
	var out := []
	_torch(out, Vector3.ZERO, Vector3.BACK, 0.87, t, 34)
	for k: float in [-1.0, 1.0]:
		Lens.lens(out, Vector3.BACK * (0.084 + k * 0.192), Vector3.RIGHT, UP, 0.298, t, FIRE)
	for i in 22:
		var angle := i * TAU / 22.0
		var a := Vector3(cos(angle), sin(angle), 0.0) * (0.283 + 0.036 * sin(t * 15.2))
		out.append(VoxelShape.cube(a, 0.093, HONEY if i % 4 == 0 else FIRE, 1.64))
	return out


static func _scarecrow(out: Array, foot: Vector3, flat: Vector3, t: float, wind: float) -> void:
	var side := flat.cross(UP)
	var growth := smoothstep(0.0, wind, t)
	var bend := sin(t * 6.07) * 0.072
	for i in 14:
		var u := i / 13.0
		var a := foot + (UP * 1.61 + side * bend) * u * growth
		out.append(VoxelShape.cube(a, 0.156, COAL if i % 4 else FIRE, 0.48))
	var middle := foot + (UP * 1.18 + side * bend) * growth
	for k: float in [-1.0, 1.0]:
		for i in 9:
			var u := i / 8.0
			var p := middle + side * k * u * 0.964 * growth
			p += UP * u * u * (0.23 + 0.269 * sin(t * 6.43 + k))
			out.append(VoxelShape.cube(p, 0.153, COAL if i % 2 else HONEY, 0.56))
			if i % 3 == 2:
				_torch(out, p, UP, 0.421, t + u, 10)
		for i in 4:
			var root := middle + side * k * (0.061 + i * 0.054)
			for j in 6:
				var p := root + (Vector3.DOWN + side * k * 0.42) * j * 0.123 * growth
				out.append(VoxelShape.cube(p, 0.128, FIRE if j % 3 else COAL, 0.41))
	var head := middle + UP * 0.417 * growth
	_torch(out, head, UP, 0.73, t)
	for k: float in [-1.0, 1.0]:
		Lens.lens(out, head + flat * k * 0.193, side, UP, 0.463, t, HONEY)


static func _arrows(out: Array, mid: Vector3, t: float) -> void:
	for k: float in [-1.0, 1.0]:
		var a := t * 4.5 + k * PI * 0.5
		for i in 12:
			var u := i / 11.0
			var angle := a + u * 2.38
			var d := Vector3(cos(angle), 0.0, sin(angle))
			var p := mid + d * 0.332 + UP * (0.054 * sin(angle * 2.0 + t * 4.32) + 0.052 * k)
			out.append(VoxelShape.cube(p, 0.076, SILK if i < 10 else Lens.PEARL, 1.68))
			if i == 11:
				for j: float in [-1.0, 1.0]:
					out.append(VoxelShape.cube(p + d * j * 0.084 + d.cross(UP) * -0.065, 0.078, SILK, 1.52))


static func paint(c: Node, out: Array) -> void:
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	var t := float(c.age)
	for e: Dictionary in c.embers:
		_torch(out, e.at, UP, 0.43 if not e.fanned else 0.65, t, 15)
		if e.panic:
			var top := Sight.point(e.f)
			if top.is_finite():
				_arrows(out, top + UP * 0.326, t)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		if c.spec.form == "raise":
			_scarecrow(out, foot, flat, t, float(c.cfg.wind_s))
		else:
			for j in range(-2, 3):
				var p := foot + side * j * 0.112 + UP * (0.074 + 0.056 * absi(j))
				out.append(VoxelShape.cube(p, 0.155, COAL if j % 2 else FIRE, 0.34))
			_torch(out, foot + UP * 0.14, UP, 1.58 + 0.43 * sin(t * 6.42 + i), t + i * 0.42, 28)
			if i % 2 == 1:
				Lens.lens(out, foot + UP * (1.18 + 0.18 * sin(t * 4.72 + i)), side, UP, 0.359, t + i, HONEY)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.081
		Lens.lens(out, a, side, flat, 0.871, t, FIRE)
		for k: float in [-1.0, 1.0]:
			for i in range(-3, 4):
				var p := a + side * 0.191 * i + flat * k * (0.538 - 0.027 * i * i)
				out.append(VoxelShape.cube(p, 0.183, COAL, 0.35))
				_torch(out, p, UP, 0.314 + 0.12 * sin(t * 4.2 + i), t + i, 7)
	if not c.ray.is_empty():
		var n := clampi(ceili(c.ray.from.distance_to(c.ray.to) / 0.114), 3, 146)
		for i in n:
			var u := float(i) / (n - 1)
			var p: Vector3 = c.ray.from.lerp(c.ray.to, u)
			out.append(VoxelShape.cube(p, 0.123, HONEY if i % 3 else FIRE, 1.46))
			var d := side.rotated(c.ray.dir, u * 24.2 - t * 10.96)
			out.append(VoxelShape.cube(p + d * 0.123, 0.084, SILK, 1.23))
	if not c.wave.is_empty():
		var u := minf(1.0, t / float(c.cfg.flash_s))
		for i in 22:
			var d := flat.rotated(UP, (i / 10.5 - 1.0) * float(c.wave.arc))
			var p: Vector3 = c.wave.a + d * float(c.wave.r) * u
			_torch(out, p, UP, 0.629 * (1.0 - u * 0.52), t + i, 9)
			if i % 4 == 0:
				Lens.lens(out, p + UP * 0.34, d.cross(UP), UP, 0.24, t + i, FIRE)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 6:
			var d := flat.rotated(UP, TAU * i / 6.0 + t * 1.52)
			var p: Vector3 = c.source.torso.global_position + d * 0.394
			_torch(out, p, UP, 0.423, t + i, 10)
			Lens.lens(out, p, d.cross(UP), UP, 0.186, t, HONEY)


static func glows(c: Node) -> Array:
	var lamps := []
	for e: Dictionary in c.embers:
		lamps.append({"at": e.at + UP * 0.114, "c": SILK if e.panic else FIRE, "e": 1.74, "r": 1.59})
		if lamps.size() >= 3:
			return lamps
	if not c.posts.is_empty():
		lamps.append({"at": c.posts[c.posts.size() >> 1] + UP, "c": FIRE, "e": 2.34, "r": 3.16})
	return lamps
