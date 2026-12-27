extends RefCounted
## A garnet dart breaks into a spreading veil of droplets. The lasting
## stains are matte and follow their real body's pose in the world.
const UP := Vector3.UP
const WINE := [Color("57162d"), Color("951d35"), Color("dd3443"), Color("ff7470")]
const PEACH := [Color("f68768"), Color("ffd5a5"), Color("fff6ce")]


static func _bead(out: Array, at: Vector3, size: float, tint: Color, energy := 0.18) -> void:
	if size > 0.011:
		out.append(VoxelShape.cube(at, size, tint, energy, 0.95, 0.91))


static func _hash(k: int, n: int) -> float:
	return fposmod(sin(k * 108.08 + n * 31.72) * 4271.71, 1.0)


static func dart(t: float, speed: float) -> Array:
	var out := []
	for k in 4:
		var a := k * PI * 0.5 + t * 5.9
		var side := Vector3(cos(a), sin(a), 0.0)
		for j in 12:
			var u := j / 11.0
			var tip := Vector3.BACK * (-0.56 + u * 0.72)
			var face := side * pow(sin(u * PI * 0.93), 1.8) * u * 0.235
			_bead(out, tip + face, 0.064 + u * 0.049, WINE[(k + 2) % 3], 0.22)
			if k % 2 == 0:
				_bead(out, tip + face * 1.33, 0.049, PEACH[1], 0.55)
		for j in 13:
			var u := j / 12.0
			var tip := Vector3.BACK * (0.18 + u * minf(t * speed, 1.05))
			var trail := side.rotated(Vector3.BACK, u * 3.2) * (0.14 + 0.11 * u)
			_bead(out, tip + trail, 0.094 - 0.062 * u, WINE[3 if j % 4 else 1], 0.32)
	_bead(out, Vector3.FORWARD * 0.62, 0.08, PEACH[2], 0.73)
	return out


static func _fog(out: Array, c: Node, g: Dictionary) -> void:
	var lead: float = c.wind.head(g)
	var trail: float = maxf(0.0, c.wind.tail(g) - 0.15)
	var drift: float = g.t
	var count := 134 if g.ring else 90
	for j in count:
		var u := _hash(j, 1)
		var d := lerpf(trail, lead, 1.0 - u * u)
		var angle := TAU * _hash(j, 2) if g.ring else float(g.half) * (2.0 * _hash(j, 2) - 1.0)
		if d > float(c.front_limit(g, angle)):
			continue
		var way := (g.dir as Vector3).rotated(UP, angle)
		var rise := (_hash(j, 3) - 0.5) * minf(1.75, 0.49 + d * 0.5) + 0.13 * sin(j + drift * 7.8)
		var mid := (g.from as Vector3) + way * d + UP * rise
		var radius := (0.075 + 0.059 * _hash(j, 5)) * (1.0 - u * 0.55)
		_bead(out, mid, radius, WINE[1 + j % 3], 0.23)
		if j % 7 == 0:
			_bead(out, mid + UP * radius * 0.66, radius * 0.54, PEACH[1], 0.59)
		if j % 4 == 1:
			_bead(out, mid - way * 0.12 - UP * 0.047, radius * 0.76, WINE[0], 0.08)


static func _fall(out: Array, foot: Vector3, side: Vector3, axis: Vector3, t: float, k: int) -> void:
	# Suspended ruby drops unravel into a scalloped curtain, leaving
	# negative space beneath its high arches.
	var lift := smoothstep(0.0, 0.36, t)
	var crest := lift * (1.83 + 0.11 * sin(t * 3.7 + k))
	for j in 16:
		var u := j / 15.0
		var along := side * ((u - 0.5) * 0.88)
		var hem := UP * (crest - sin(PI * u) * 0.73 * lift + 0.08)
		var flutter := axis * (sin(u * 5.3 + k + t * 3.3) * 0.12)
		var q := foot + along + hem + flutter
		_bead(out, q, 0.12, WINE[2 if j % 4 else 1], 0.27)
		_bead(out, q + UP * 0.095, 0.063, PEACH[0], 0.42)
		if j % 5 == 2:
			var h := (hem.y - 0.08) * 0.92
			for n in 6:
				var a := fposmod(t * 1.17 + 0.27 * j + n / 6.0 + k * 0.18, 1.0)
				_bead(out, q - UP * a * h + axis * sin(a * TAU) * 0.075,
					0.066 + 0.035 * a, WINE[1 + n % 3], 0.14)
	_bead(out, foot + UP * 0.12, 0.155, WINE[2], 0.31)


static func _flower(out: Array, foot: Vector3, t: float, size: float, rise: bool) -> void:
	for k in 7:
		var spin := TAU * k / 7.0 + 0.17 * sin(t * 1.2)
		var dir := Vector3(sin(spin), 0, cos(spin))
		var side := dir.cross(UP)
		for j in 15:
			var u := j / 14.0
			var point := foot + dir * u * size + UP * (0.074 + 0.036 * sin(t * 4.2 + j))
			var width := sin(PI * u) * size * 0.31
			_bead(out, point + side * width, 0.093, WINE[2], 0.24)
			_bead(out, point - side * width, 0.088, WINE[1], 0.21)
			if j % 3 == 2:
				_bead(out, point, 0.067, PEACH[1], 0.42)
		if rise:
			for j in 24:
				var u := fposmod(t * 0.82 + j / 24.0 + k * 0.31, 1.0)
				var at := foot + dir * (u * size * 1.5) + UP * (0.12 + 6.22 * u * (1.0 - u))
				var size_ := 0.051 + 0.064 * sin(u * PI)
				_bead(out, at + side * sin(u * 5.7 + k) * 0.11, size_, WINE[2 + j % 2], 0.31)
				if j % 6 == 1:
					_bead(out, at + UP * size_, size_ * 0.62, PEACH[0], 0.56)


static func _stain(out: Array, part: VoxelPart, t: float, left: float, spreads: int) -> void:
	if not is_instance_valid(part) or part.missing or part.severed:
		return
	var frame := part.global_transform
	var half := part.half_ext
	var scale := clampf(half.length() * 0.2, 0.045, 0.095)
	var fade := smoothstep(0.0, 0.36, left)
	var bloom := smoothstep(0.0, 0.29, t)
	for k in spreads:
		# Irregular patches on front, back and flanks. Drops follow the
		# limb pose rather than hanging where the first hit happened.
		var normal := Vector3.FORWARD.rotated(UP, PI * 0.5 * (k % 4))
		var edge := normal.cross(UP)
		var centre := normal * half + normal * 0.029
		centre += edge * half * (_hash(k, 2) - 0.5) * 1.38 + UP * half.y * (0.72 - _hash(k, 5) * 1.24)
		var drip := 0.12 + 0.47 * _hash(k, 4)
		for j in 7:
			var u := j / 6.0
			var reach := (1.0 - u * 0.74) * scale * fade
			var lp := centre - UP * (drip * u * half.y * bloom)
			lp += edge * (0.33 * scale * sin(9.0 * u + k))
			_bead(out, frame * lp, reach * 1.33, WINE[(j + k) % 3], 0.09)
			if j < 3:
				_bead(out, frame * (lp + edge * reach), reach, WINE[2], 0.14)


static func paint(out: Array, c: Node) -> void:
	var t: float = c.age
	var axis: Vector3 = c.flat_aim()
	var side := axis.cross(UP)
	for g: Dictionary in c.wind.gusts:
		_fog(out, c, g)
	if not c.jet.is_empty():
		var start: Vector3 = c.jet.from
		var tip: Vector3 = c.jet.to
		var n := clampi(ceili(start.distance_to(tip) / 0.09), 2, 145)
		for j in n:
			var u := j / float(n)
			var curl := sin(u * 23.0 - t * 12.0)
			var p := start.lerp(tip, u) + side * 0.033 * curl
			_bead(out, p, 0.096, WINE[2], 0.28)
			if j % 4 == 0:
				_bead(out, p + UP * 0.065, 0.058, PEACH[0], 0.34)
	if c.spec.form == "wall":
		for k in c.posts.size():
			_fall(out, c.posts[k], side, axis, t, k)
	elif not c.posts.is_empty():
		_flower(out, c.posts[0], t, float(c.cfg.raise_m) * 0.56, true)
	if not c.trap.is_empty():
		_flower(out, c.trap.at, t, float(c.trap.r) * 0.74, false)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var pose: Transform3D = c.source.torso.global_transform
		for j in 37:
			var u := j / 36.0
			var at := pose * Vector3(0.34 * sin(TAU * u), 0.16 * sin(2.0 * TAU * u - t * 4.6), 0.27 * cos(TAU * u))
			_bead(out, at, 0.082, WINE[j % 3 + 1], 0.32)
	for q: Dictionary in c.splashes:
		var s := clampf((t - float(q.born)) / 0.37, 0, 1)
		for k in 17:
			var p := (q.at as Vector3) + (q.dir as Vector3) * s * _hash(k, 6) * 0.65
			p += (side * sin(k * 2.81) + UP * cos(k * 2.81)) * sqrt(s) * 0.61
			_bead(out, p, 0.076 * (1 - s), PEACH[k % 3], 0.53)
	for q: Dictionary in c.stains.values():
		if not is_instance_valid(q.body) or not c.marked(q.body):
			continue
		var f: Fighter = q.body
		var elapsed := t - float(q.born)
		var left := float(q.end) - t
		_stain(out, f.torso, elapsed, left, 12)
		var drawn := 0
		for p: VoxelPart in f.parts:
			if p == f.torso or not is_instance_valid(p) or p.missing or p.severed:
				continue
			_stain(out, p, elapsed, left, 3)
			drawn += 1
			if drawn >= 5:
				break
