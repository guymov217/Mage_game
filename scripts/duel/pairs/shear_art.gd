extends RefCounted
## A comb of white streamers, visibly broadening from the wand. Little
## folded darts tumble between the streamers. No core or single wide edge.
const WHITE := Color("e4f1fb")
const SILVER := Color("93aaba")
const STRAW := Color("f6e995")
const BRASS := Color("c5a65d")
const UP := Vector3.UP


static func sights(c: Node, g: Dictionary) -> void:
	g.ribs.clear()
	var d: Vector3 = g.dir
	var side := d.cross(UP)
	side = side.normalized() if side.length_squared() > 0.001 else Vector3.RIGHT
	var high := side.cross(d).normalized()
	var r := tan(float(g.half))
	for i in 13:
		var angle := i * 2.4
		var u := sqrt(i / 12.0)
		var off := side * cos(angle) + high * sin(angle) * 0.74
		var way := (d + off * r * u).normalized()
		var ray := PhysicsRayQueryParameters3D.create(g.from, g.from + way * g.far, c.MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
		var far := float(g.far) if hit.is_empty() else (g.from as Vector3).distance_to(hit.position)
		g.ribs.append({"way": way, "far": far, "cross": off})


static func feather(out: Array, p: Vector3, d: Vector3, angle: float, size: float) -> void:
	var cross := d.cross(UP)
	cross = cross.normalized() if cross.length_squared() > 0.0001 else Vector3.RIGHT
	var e := cross.rotated(d, angle)
	for i in range(-2, 3):
		var q := p + d * i * size + e * size * (i * 0.44)
		var broad := 1.21 - absf(i * 0.21)
		out.append(VoxelShape.cube(q, size * broad, STRAW, 0.88, 1.0, 0.93))
		if absi(i) <= 1:
			out.append(VoxelShape.cube(q + e * size * 0.89, size * 0.87, BRASS, 0.31, 1.0, 0.92))


static func _ribbon(out: Array, tip: Vector3, d: Vector3, off: Vector3, span: float, phase: float, wide: float) -> void:
	for i in 7:
		var u := i / 7.0
		var curl := off * sin(phase + u * 3.2) * span * 0.16
		var p := tip - d * (u * span) + curl
		out.append(VoxelShape.cube(p, wide * (1.0 - u * 0.66), WHITE if i < 4 else SILVER, 0.69))


static func _gust(c: Node, g: Dictionary, out: Array) -> void:
	var front: float = c.wind.head(g)
	var back: float = c.wind.tail(g)
	var t := float(g.t)
	if g.ring:
		var rise: bool = c.spec.form == "rune"
		var whirl: bool = c.spec.form == "burst"
		for i in 26:
			var a := TAU * i / 26.0 + (t * 4.8 if whirl else 0.0)
			var d := Vector3(cos(a), 0.0, sin(a))
			var side := d.cross(UP)
			var u := fposmod(i * 0.372 + t * 1.9, 1.0)
			var r := lerpf(back, front, u if whirl else 0.94)
			var at: Vector3 = g.from + d * r + UP * 0.12 * sin(i * 2.41)
			var way := d
			if whirl:
				at += UP * (u * 1.18 - 0.57)
				way = side
			elif rise:
				at = g.from + d * minf(0.91, r) + UP * (0.05 + 2.11 * u)
				way = (UP + side * 0.35).normalized()
			_ribbon(out, at, way, side, 0.47, a, 0.067)
			if g.armed:
				feather(out, at, way, t * 6.4 + i * 1.4, 0.062)
		return
	for i in g.ribs.size():
		var rib: Dictionary = g.ribs[i]
		var reach := minf(front, float(rib.far))
		if reach < back + 0.04:
			continue
		var d: Vector3 = rib.way
		var count := clampi(ceili((reach - back) / 1.72), 1, 8)
		for j in count:
			var u := (j + fposmod(t * 2.7 + i * 0.62, 1.0)) / count
			var r := lerpf(back, reach, u)
			if r < 0.65:
				continue
			var p: Vector3 = g.from + d * r
			var span := minf(0.97, r - back)
			_ribbon(out, p, d, rib.cross, span, i + t * 4.8, 0.089)
			if g.armed:
				feather(out, p, d, i * 0.8 + t * 7.0, 0.056)
		if g.armed and reach > 0.55:
			feather(out, g.from + d * reach, d, i * 1.9 - t * 5.4, 0.064)


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for g: Dictionary in c.wind.gusts:
		_gust(c, g, out)
	for w: Dictionary in c.wisps:
		var u := (t - float(w.born)) / float(c.cfg.shred_s)
		for j in 3:
			var curl := side * sin(u * 5.4 + j * 2.34) * u * 0.38
			var drift := UP * (u * (0.69 + 0.22 * j) - u * u * 1.12)
			var p: Vector3 = w.at + w.dir * u * (1.21 + 0.18 * j) + curl + drift
			_ribbon(out, p, w.dir, side, 0.16, j + u * 7.0, 0.045 * (1.0 - u))
	for i in c.posts.size():
		var base: Vector3 = c.posts[i]
		for j in 4:
			var u := fposmod(t * 1.77 + j * 0.25 + i * 0.61, 1.0)
			var point := base + UP * (0.16 + u * 1.81) + side * sin(u * 5.6 + i) * 0.19
			_ribbon(out, point, UP, side, 0.44, i + u * 2.7, 0.069)
			feather(out, point, UP, i + t * 4.0 + j, 0.066)
	if c.hunt.is_finite():
		var open := clampf(t / float(c.cfg.devil_rise_s), 0.0, 1.0)
		for i in 64:
			var u := fposmod(i / 64.0 + t * 0.49, 1.0)
			var d := flat.rotated(UP, u * TAU * 3.0 + t * 1.4 + (PI if i % 2 else 0.0))
			var r := float(c.cfg.devil_m) * (0.16 + 0.77 * u * u)
			var at: Vector3 = c.hunt + (UP * u * float(c.cfg.devil_top_m) + d * r) * open
			var way := (d.cross(UP) + UP * 0.24).normalized()
			_ribbon(out, at, way, d, 0.58, u * TAU, 0.081)
			if c._edges and i % 2 == 0:
				feather(out, at, way, t * 4.8 + i, 0.074)
	if not c.trap.is_empty():
		for i in 7:
			var d := flat.rotated(UP, TAU * i / 7.0)
			var sideway := d.cross(UP)
			var r := float(c.trap.r)
			for j in 3:
				var at: Vector3 = c.trap.at + d * r * (0.26 + j * 0.21) + sideway * r * 0.09 * j
				var dir := (d + sideway * j * 0.5).normalized()
				feather(out, at + UP * 0.074, dir, 0.0, 0.07)
				if j == 2:
					_ribbon(out, at + UP * 0.17, UP, d, 0.16, t * 2.4 + i, 0.049)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 15:
			var u := i / 15.0
			var d := flat.rotated(UP, u * TAU * 2.0 + 3.9 * t)
			var at: Vector3 = c.source.torso.global_position + d * 0.43 + UP * (u * 0.91 - 0.56)
			feather(out, at, d.cross(UP), u * TAU + t * 3.6, 0.044)
