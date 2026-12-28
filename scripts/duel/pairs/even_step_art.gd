extends RefCounted
## A folding surveyor's fan, straight crossbars and engraved graduations.
## Keep the interior open so a casting hand stays visible down the lane.
const SEA := [Color("184762"), Color("3b91ab"), Color("62cbd2"), Color("a5eee0")]
const RIM := [Color("d4ffef"), Color("fffde4"), Color("ffc663")]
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


static func _front(out: Array, q: Dictionary, t: float) -> void:
	var a: Vector3 = q.from
	var axis: Vector3 = q.dir
	var side := axis.cross(UP).normalized()
	var top := side.cross(axis)
	if q.ring:
		for i in 14:
			var d := axis.rotated(UP, TAU * i / 14.0)
			var hit := a + d * float(q.head)
			var width := 0.168 * float(q.head)
			var x := d.cross(UP)
			rule(out, hit + x * width, hit - x * width, SEA[3], 0.085)
			rule(out, hit - d * 0.31, hit, RIM[1], 0.065)
			mark(out, hit + UP * 0.08, 0.081, RIM[2], 0.48)
		return
	var arc := float(q.half) > 0.0
	var wide := float(q.head) * tan(float(q.half)) if arc else float(q.r)
	var base := float(q.tail) * tan(float(q.half)) if arc else float(q.r)
	var from := a + axis * float(q.tail)
	var to := a + axis * float(q.head)
	for k: float in [-1.0, 1.0]:
		rule(out, from + side * k * base, to + side * k * wide, SEA[2], 0.079, true)
		rule(out, to + side * k * wide - top * 0.22, to + side * k * wide + top * 0.22, RIM[2], 0.073)
	rule(out, to - side * wide, to + side * wide, RIM[0], 0.085, true)
	for j in 17:
		var u := fposmod(j * 0.289 + t * 1.16, 1.0)
		var f := fposmod(j * 0.38, 1.0) * 1.84 - 0.92
		var p := from.lerp(to, u) + (side * f + top * sin(j * 5.32) * 0.29) * lerpf(base, wide, u)
		rule(out, p, p - axis * 0.29, RIM[1] if j % 3 else SEA[2], 0.055)


static func paint(out: Array, c: Node) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for q: Dictionary in c.fronts:
		_front(out, q, t)
	if not c.steady.is_empty():
		_front(out, c.steady, t)
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		var h := float(c.cfg.wall_h) * smoothstep(0.0, float(c.cfg.arm_s), t)
		var swing := sin(i * 1.64 + t * 6.53) * 0.081
		rule(out, a, a + UP * h, SEA[1], 0.091, true)
		rule(out, a + side * 0.12, a + side * 0.12 + UP * h, SEA[3], 0.057)
		for j in 6:
			var pos := a + UP * h * (j / 6.0 + 0.11)
			rule(out, pos - side * 0.18, pos + side * 0.19 + flat * swing, RIM[2] if j % 2 == 0 else SEA[2], 0.068)
		mark(out, a + UP * h, 0.147, RIM[1], 0.48)
		if i > 0 and a.distance_to(c.posts[i - 1]) < 1.0:
			rule(out, a + UP * h, c.posts[i - 1] + UP * h, SEA[3], 0.081)
	if c.mouth.is_finite():
		var a: Vector3 = c.mouth
		for i in 9:
			var axis := flat.rotated(UP, TAU * i / 9.0)
			var p := a + axis * 0.48
			rule(out, p + UP * 0.08, a + UP * (0.39 + t * 0.8), SEA[2], 0.077)
			mark(out, p + UP * 0.14, 0.136, RIM[2], 0.42)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at + UP * 0.066
		var r := float(c.trap.r)
		for i in range(-4, 5):
			var angle := i * 0.257
			var d := flat.rotated(UP, angle)
			rule(out, a - flat * 0.4 * r, a + d * r * 0.78, SEA[1 if i % 2 else 3], 0.069)
			mark(out, a + d * r * 0.78 + UP * smoothstep(0.0, float(c.cfg.arm_s), t) * 0.08, 0.094, RIM[2], 0.46)
	if c.coat > 0.0:
		for foot: Vector3 in c.Growth.feet(c.source):
			for s: float in [-1.0, 1.0]:
				rule(out, foot + UP * 0.064 + side * s * 0.117 - flat * 0.17, foot + UP * 0.064 + side * s * 0.117 + flat * 0.21, RIM[2], 0.062)
				rule(out, foot + side * 0.121 * s, foot + side * 0.13 * s + UP * 0.29, SEA[2], 0.069)
	for q: Dictionary in c.tracks.values():
		if not is_instance_valid(q.f):
			continue
		var top: Vector3 = q.f.torso.global_position
		var finish: Vector3 = q.start + q.axis * q.want
		rule(out, top, finish, SEA[2], 0.062, true)


static func glow(c: Node) -> Array:
	if not c.posts.is_empty():
		return [{"at": c.posts[c.posts.size() >> 1] + UP, "c": SEA[2], "r": 2.94, "e": 0.76}]
	if c.mouth.is_finite():
		return [{"at": c.mouth + UP * 0.72, "c": SEA[3], "r": 2.16, "e": 0.67}]
	return []
