extends RefCounted
## A split sandstone keystone with a pink crystal seam. Only
## a real concussion gets a little flight of five-pointed stars.
const Mind := preload("res://scripts/duel/pairs/mind_motion.gd")
const Brow := preload("res://scripts/duel/pairs/stone_brow.gd")
const UP := Vector3.UP
const PINK := Color("ff428e")
const PEARL := Color("ffe1e7")
const GOLD := Color("ffd070")
const CLAY := Color("b4774b")
const BROWN := Color("5e3846")
const RED := Color("ad2858")


static func print_of(head: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[CLAY, BROWN, PINK if head else GOLD], "cold":[PEARL, CLAY], "emit":0.47, "size":0.059,
		"fill":0.14, "climb_s":0.094, "burn_s":0.21, "linger_s":0.54, "top":1.0}


static func _stone(out: Array, at: Vector3, size: float, t: float) -> void:
	var unit := size * 0.207
	var spin := Basis(Vector3(0.7, 0.2, 0.4).normalized(), t * 5.1)
	for i in range(-2,3):
		for j in range(-2,3):
			var width := 2 if absi(i) + absi(j) <= 2 else 1
			if absi(i) + absi(j) > 3:
				continue
			for k in [-width,width]:
				var p := at + spin * Vector3(i,j,k) * unit
				var seam := i == signi(j) or j == 0 and absi(i) == 2
				var col := BROWN if i + j < -1 else CLAY
				if seam:
					col = PEARL if i == 0 else PINK
				out.append(VoxelShape.cube(p, unit * 1.26, col, 1.24 if seam else 0.04))
			if absi(i) == 2 or absi(j) == 2:
				out.append(VoxelShape.cube(at + spin * Vector3(i,j,0) * unit, unit * 1.34, PINK, 0.83))


static func shot(t: float, speed: float) -> Array:
	var out := []
	_stone(out, Vector3.ZERO, 0.384, t)
	for i in 16:
		var u := i / 16.0
		var angle := t * 13.7 - u * 7.1
		var p := Vector3(cos(angle), sin(angle), 0.0) * (0.23 - u * 0.17)
		p.z = minf(t * speed, 0.97) * u
		out.append(VoxelShape.cube(p, 0.071 - u * 0.042, PEARL if i % 4 == 0 else PINK, 1.36 - u))
	return out


static func _star(out: Array, at: Vector3, x: Vector3, y: Vector3, size: float, theta: float, gold := false) -> void:
	out.append(VoxelShape.cube(at, size * 0.71, PEARL, 1.5))
	for i in 5:
		var a := theta + TAU * i / 5.0
		var d := x * sin(a) + y * cos(a)
		out.append(VoxelShape.cube(at + d * size * 0.53, size * 0.42, GOLD if gold else PINK, 1.03))
		out.append(VoxelShape.cube(at + d * size * 0.82, size * 0.27, GOLD if gold else PINK, 1.54))


static func _summit(out: Array, at: Vector3, d: Vector3, s: float, t: float) -> void:
	var r := d.cross(UP)
	for i in 5:
		var dir := d.rotated(UP, TAU * i / 5.0)
		for j in 6:
			var u := float(j) / 5.0
			var p := at + dir * (0.82 - 0.67 * u) * s + UP * s * (0.078 + u * u * 0.22)
			var hot := (int(t * 12.7) - j) % 6 == 0
			out.append(VoxelShape.cube(p, s * (0.138 + 0.053 * u), PEARL if hot else (PINK if j % 2 else CLAY), 1.15 if hot else 0.43))
	_star(out, at + UP * s * 0.41, r, d, s * 0.42, 0.0)


static func paint(c: Node, out: Array) -> void:
	var now: float = c.age
	var d: Vector3 = c.flat_aim()
	var r := d.cross(UP)
	if not c.trap.is_empty():
		_summit(out, c.trap.at, d, 1.09, now)
	if not c.pillar.is_empty():
		var opened: bool = c.pillar.has("opened")
		var u := clampf((now - float(c.pillar.get("opened", now))) / float(c.cfg.raise_s), 0.0, 1.0)
		var foot: Vector3 = c.pillar.foot
		if opened:
			foot = foot.lerp(c.pillar.to, sqrt(u))
		_summit(out, foot, d, 0.99, now)
		var height := 0.78 + u * 1.24
		for i in 6:
			for j in 4:
				var v := r.rotated(UP, TAU * j / 4.0 + i * 0.32)
				var p := foot + UP * (i + 0.52) * height / 6.0 + v * 0.159
				out.append(VoxelShape.cube(p, 0.29, BROWN if j % 2 else CLAY, 0.18))
		_stone(out, foot + UP * height, 0.61, now * 0.21)
	for q: Dictionary in c.rack:
		for i in range(-2,3):
			for j in 4:
				var u := float(q.w) / 5.0
				var p: Vector3 = q.foot + r * i * u + UP * float(q.h) * (j + 0.54) / 4.0
				out.append(VoxelShape.cube(p, u * 1.19, BROWN if (i + j) % 3 == 0 else CLAY, 0.18))
		_stone(out, q.at, 0.52, now * 0.11)
		for i in 2:
			var x := -1.0 if i == 0 else 1.0
			out.append(VoxelShape.cube(q.at + r * x * 0.32 - UP * 0.14, 0.155, PINK, 0.9))
	for q: Dictionary in c.rain:
		var u := clampf((now - float(q.start)) / (float(q.ends) - float(q.start)), 0.0, 1.0)
		var p: Vector3 = q.from.lerp(q.at, 1.0 - pow(1.0 - u, 3.0))
		_stone(out, p, 0.42, now)
		for i in 3:
			out.append(VoxelShape.cube(q.at - UP * (0.31 + 0.124 * i + u * 0.16), 0.066 - i * 0.01, PINK, 1.17))
	if c.coat > 0.0:
		for i in 2:
			var p: Vector3 = c.source.torso.global_position + r * (0.37 if i == 0 else -0.37) + UP * 0.21
			_stone(out, p, 0.26, now * 0.28)
	if not c.ray.is_empty():
		var n := clampi(ceili(c.ray.from.distance_to(c.ray.to) / 0.13), 3, 120)
		for j in n:
			var u := fposmod(float(j) / n + now * 1.1, 1.0)
			var p: Vector3 = c.ray.from.lerp(c.ray.to, u)
			p += r * 0.053 * sin(u * 13.0 + now * 6.0)
			out.append(VoxelShape.cube(p, 0.09 if j % 4 else 0.14, PINK if j % 4 else CLAY, 0.71 if j % 4 else 0.07))
	for f: Fighter in c.dizzy:
		if not is_instance_valid(f) or not Mind.owns(c, f):
			continue
		var at := Brow.top(f) + UP * 0.337
		for i in 4:
			var a := now * 6.6 + i * TAU / 4.0
			var v := d.rotated(UP, a)
			var p := at + v * float(c.cfg.star_m) + UP * 0.096 * sin(a * 2.0)
			_star(out, p, r, UP, 0.134 + 0.02 * sin(a), now * 4.0, i == 1)
			for j in 3:
				var trail := at + v.rotated(UP, -(j + 1.0) * 0.21) * float(c.cfg.star_m)
				out.append(VoxelShape.cube(trail, 0.043 - j * 0.008, PINK, 1.1))
