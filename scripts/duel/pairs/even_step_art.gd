extends RefCounted
## One ruled line, white and gold, with its ticks, on the floor and a little way up what stands at its ends; and grey wind in
## straight strokes that lie side by side as if a comb had gone through it. A round line is a row of dashes with clear gaps,
## never a closed ring. Force's edge, Air's breath: nothing here bends, and nothing is violet.
const GREY := [Color("5d6a72"), Color("8fa0a8"), Color("b9c7cc"), Color("dfe9ea")]
const RIM := [Color("fffdf2"), Color("fff0c2"), Color("ffc663")]
const DUST := [Color("8d8170"), Color("a39a8a"), Color("6d6658")]
const UP := Vector3.UP


static func mark(out: Array, a: Vector3, size: float, tint: Color, e := 0.23) -> void:
	if size > 0.008:
		out.append(VoxelShape.cube(a, size, tint, e, 0.89, 0.76))


static func rule(out: Array, a: Vector3, b: Vector3, tint: Color, step: float, tick := false) -> void:
	var n := clampi(ceili(a.distance_to(b) / step), 1, 89)
	for j in n + 1:
		var p := a.lerp(b, float(j) / n)
		mark(out, p, step * 0.86, tint, 0.41)
		if tick and j % 4 == 0:
			mark(out, p + UP * step * 0.88, step, RIM[2], 0.39)


## The points of a row's line on the real floor, once, from its middle outward: [at, tick (0 none, 1 short, 2 long), way, order 0..1, up the wall].
static func ink(c: Node, q: Dictionary) -> Array:
	var out := []
	var from: Vector3 = q.from
	var goal := float(q.goal)
	var gap := float(c.cfg.ink_m)
	var wide := float(q.band) if float(q.band) > 0.0 else goal * (float(q.half) if q.round else tan(float(q.half)))
	wide = minf(wide, goal * PI) if q.round else wide
	var n := clampi(floori(wide / gap), 3, 90)
	for side: int in [-1, 1]:
		var last := Vector3.INF
		for i in n + 1:
			if i == 0 and side < 0:
				continue
			if q.round and i % 9 > 5:        # (clear gaps: never a closed ring)
				last = Vector3.INF
				continue
			var x := gap * i * side
			var d: Vector3 = q.axis
			var p := from + d * goal + d.cross(UP).normalized() * x
			if q.round:
				d = d.rotated(UP, -x / maxf(goal, 0.1))
				p = from + d * goal
			var foot: Vector3 = c.ground(p + UP * 1.1, 1.8)
			var order := float(i) / n
			if not foot.is_finite():
				if last.is_finite():
					for k in 9:
						out.append([last + UP * gap * (k + 1), 1 if k % 4 == 3 else 0, d, order, true])     # (up the wall at its end)
				break
			if last.is_finite() and (absf(foot.y - last.y) > 0.6 or not c.sees(last + UP * 0.12, foot + UP * 0.12)):
				for k in 9:
					out.append([last + UP * gap * (k + 1), 1 if k % 4 == 3 else 0, d, order, true])
				break
			out.append([foot + UP * 0.03, 2 if i % 10 == 0 else (1 if i % 2 == 0 else 0), d, order, false])
			last = foot
	return out


static func _line(out: Array, c: Node, q: Dictionary) -> void:
	var t: float = c.age - float(q.born)
	var grown := clampf(t / 0.14, 0.0, 1.0)
	var size := float(c.cfg.ink_m)
	var glow := 0.95
	if float(q.shut) >= 0.0:
		var u: float = (c.age - float(q.shut)) / float(c.cfg.line_stays_s)
		glow = lerpf(1.9, 0.5, minf(1.0, u * 4.0)) * (1.0 - smoothstep(0.7, 1.0, u))
		size *= 1.0 - smoothstep(0.75, 1.0, u) * 0.9
	for e: Array in q.ink:
		if float(e[3]) > grown:
			continue
		mark(out, e[0], size * 1.02, RIM[0], glow)
		if e[4]:
			continue
		for k in int(e[1]) * 2:
			mark(out, (e[0] as Vector3) - (e[2] as Vector3) * size * (k + 1.0), size * 0.72, RIM[2] if int(e[1]) == 2 else RIM[1], glow * 0.8)


## The comb: straight grey strokes that go with the row, low over the floor, all one way and all at one speed.
static func _comb(out: Array, c: Node, q: Dictionary) -> void:
	if float(q.shut) >= 0.0 or c.age < float(q.at) - 0.12:
		return
	var from: Vector3 = q.from
	var comb := float(q.comb)
	var lanes := 15
	for i in lanes:
		var u := (float(i) + 0.5) / lanes * 2.0 - 1.0
		var d: Vector3 = q.axis
		var base := from
		if float(q.band) > 0.0:
			base += d.cross(UP).normalized() * u * float(q.band)
		else:
			d = d.rotated(UP, u * minf(float(q.half), PI))
		for lift: float in [0.16, 0.82, 1.46]:
			var k: float = c.rnd(i, int(lift * 10.0))
			var head := comb - 0.25 - k * 0.7
			var tail := head - 0.55 - 0.7 * k
			if head < float(q.start) - 0.4:
				continue
			var a := base + d * maxf(tail, float(q.start) - 1.2) + UP * (lift + k * 0.2)
			rule(out, a, base + d * head + UP * (lift + k * 0.2), GREY[2 + i % 2] if lift > 0.5 else GREY[1], 0.042)
	# The drawer's own front: a hair of white over the floor where the row stands now.
	for i in 17:
		var u := float(i) / 16.0 * 2.0 - 1.0
		var d: Vector3 = q.axis
		var p := from + d * comb + d.cross(UP).normalized() * u * float(q.band)
		if float(q.band) <= 0.0:
			d = d.rotated(UP, u * minf(float(q.half), PI))
			p = from + d * comb
		mark(out, p + UP * 0.06, 0.05, RIM[0], 0.55)


## The gust on its way to them: strokes only.
static func _front(out: Array, c: Node, q: Dictionary) -> void:
	var a: Vector3 = q.from
	var axis: Vector3 = q.dir
	var side := axis.cross(UP).normalized()
	var arc := float(q.half) > 0.0
	for j in 26:
		var u: float = c.rnd(j, 3) * 1.9 - 0.95
		var lift: float = (c.rnd(j, 5) - 0.5) * 0.7
		var d := axis
		var base := a
		if q.ring:
			d = axis.rotated(UP, TAU * (j + 0.5) / 26.0)
		elif arc:
			d = axis.rotated(UP, u * float(q.half))
		else:
			base += side * u * float(q.r)
		var head := lerpf(float(q.tail), float(q.head), fposmod(c.rnd(j, 7) + c.age * 1.6, 1.0))
		var long := 0.5 + 0.6 * float(c.rnd(j, 9))
		if head - long > 0.1:
			rule(out, base + d * (head - long) + UP * lift * minf(1.0, head * 0.4), base + d * head + UP * lift * minf(1.0, head * 0.4), GREY[1 + j % 3], 0.045)


static func paint(out: Array, c: Node) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for q: Dictionary in c.rows:
		_line(out, c, q)
		_comb(out, c, q)
	for q: Dictionary in c.fronts:
		_front(out, c, q)
	if not c.steady.is_empty():
		_front(out, c, c.steady)
	# The wall: a pane ruled in upright strokes, its foot and the line two metres behind it.
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		var h := float(c.cfg.wall_h) * smoothstep(0.0, float(c.cfg.arm_s), t)
		rule(out, a, a + UP * h, RIM[0], 0.06, true)
		for j in 5:
			var x := a + side * (0.13 + 0.13 * j - 0.39)
			var y := fposmod(c.rnd(i, j) + t * 0.9, 1.0)
			rule(out, x + UP * h * y * 0.7, x + UP * h * (y * 0.7 + 0.28), GREY[2 + j % 2], 0.04)
		if i > 0 and a.distance_to(c.posts[i - 1]) < 1.2:
			rule(out, a + UP * 0.04, c.posts[i - 1] + UP * 0.04, RIM[1], 0.07, true)
	if c.mouth.is_finite():
		var a: Vector3 = c.mouth
		for i in 9:
			var axis := flat.rotated(UP, TAU * i / 9.0)
			rule(out, a + axis * 0.2 + UP * 0.05, a + axis * (0.2 + t * 1.3) + UP * 0.05, RIM[0], 0.055)
			rule(out, a + axis * 0.32 + UP * 0.1, a + axis * 0.32 + UP * (0.2 + t * 1.6), GREY[2 + i % 2], 0.045)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.04
		var r := float(c.trap.r)
		var on := smoothstep(0.0, float(c.cfg.arm_s), t)
		for i in range(-3, 4):
			var x := side * i * r * 0.27
			rule(out, a + x - flat * r * 0.7, a + x + flat * r * (0.7 if i != 0 else 0.98), RIM[0] if i == 0 else GREY[2], 0.05)
		rule(out, a + flat * r * 0.98 - side * r * 0.5, a + flat * r * 0.98 + side * r * 0.5, RIM[1].lerp(RIM[2], on), 0.06, true)
	if c.coat > 0.0:
		for foot: Vector3 in c.Growth.feet(c.source):
			for s: float in [-1.0, 1.0]:
				rule(out, foot + UP * 0.05 + side * s * 0.117 - flat * 0.17, foot + UP * 0.05 + side * s * 0.117 + flat * 0.21, RIM[2], 0.05)
				rule(out, foot + side * 0.121 * s, foot + side * 0.13 * s + UP * 0.26, GREY[3], 0.045)


static func glow(c: Node) -> Array:
	for q: Dictionary in c.rows:
		if not q.ink.is_empty():
			var e := 1.5 if float(q.shut) < 0.0 else 1.1 * maxf(0.0, 1.0 - (c.age - float(q.shut)) / float(c.cfg.line_stays_s))
			return [{"at": (q.ink[0][0] as Vector3) + UP * 0.5, "c": RIM[1], "r": 4.4, "e": e}]
	if not c.posts.is_empty():
		return [{"at": c.posts[c.posts.size() >> 1] + UP, "c": RIM[1], "r": 2.94, "e": 0.7}]
	if c.mouth.is_finite():
		return [{"at": c.mouth + UP * 0.72, "c": RIM[1], "r": 2.16, "e": 0.67}]
	return []
