extends RefCounted
## White split lancets carry a visible red capillary. The reverse order
## grows dark garnets, with hooked teeth on their silver margins.
const UP := Vector3.UP
const WHITE := Color("effcff")
const COLD := Color("67e5f5")
const DEEP := Color("2473aa")
const VEIN := Color("ef3451")
const ROSE := Color("ff9c97")
const WINE := Color("62142e")
const RIME := [DEEP, COLD, WHITE, VEIN]
const RUBY := [WINE, Color("a11f45"), Color("c4335a"), ROSE]


static func flash(chill: bool) -> Dictionary:
	return {"kind": "plaster", "colors": RIME if chill else RUBY, "cold": [WINE, DEEP],
		"fill": 0.081, "size": 0.048, "climb_s": 0.12, "burn_s": 0.23, "linger_s": 0.52, "emit": 0.86, "top": 0.78}


static func _line(out: Array, a: Vector3, b: Vector3, w: float, color: Color, light: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / w), 1, 46)
	for i in n + 1:
		out.append(VoxelShape.cube(a.lerp(b, i / float(n)), w, color, light, 1.0, 0.84))


static func _crystal(out: Array, at: Vector3, way: Vector3, span: float, r: float, cold: bool, t: float) -> void:
	var side := way.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var n := clampi(ceili(span / maxf(r * 0.59, 0.025)), 5, 22)
	for i in n:
		var u := float(i) / n
		var k := 1.0 - u * 0.79 if cold else 0.41 + sin(PI * u) * 0.72
		var a := at + way * u * span
		var width := r * k
		var axis := side.rotated(way, 0.37 + u * 0.41 + t * 0.32)
		out.append(VoxelShape.cube(a, width * 1.44, COLD if cold else WINE, 0.34, 1.0, 0.89))
		out.append(VoxelShape.cube(a + axis * width * 0.62, width * 0.68, WHITE if cold else VEIN, 0.76))
		out.append(VoxelShape.cube(a - axis.cross(way) * width * 0.81, width * 0.51, VEIN if cold else ROSE, 1.06))
	out.append(VoxelShape.cube(at + way * span, r * 0.45, WHITE, 1.29))


static func flying(t: float, _speed: float, cold: bool, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	_crystal(out, Vector3.BACK * 0.27, Vector3.FORWARD, 0.74, 0.157 if cold else 0.125, cold, t)
	for i in 3:
		var d := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * i / 3.0 + t * 4.7)
		var end := d * (0.19 if cold else 0.12) + Vector3.BACK * (0.43 if cold else 0.68)
		_line(out, Vector3.FORWARD * 0.14, end, 0.058, COLD if cold else VEIN, 0.51)
		_line(out, end, end + Vector3.BACK * 0.21, 0.039, VEIN if cold else WHITE, 0.92)
	return out


static func _gate(out: Array, pos: Vector3, d: Vector3, h: float, cold: bool, t: float) -> void:
	var side := d.cross(UP)
	if cold:
		# Two widely split, forked blue lancets around a heart valve.
		for s: float in [-1.0, 1.0]:
			var start := pos + side * s * 0.135
			var high := pos + side * s * 0.31 + UP * h
			_line(out, start, high, 0.127, COLD, 0.51)
			_line(out, start - d * 0.081, high - d * 0.081, 0.053, WHITE, 0.81)
			for i in 2:
				var top := start.lerp(high, 0.43 + i * 0.36)
				_line(out, top, top - side * s * 0.21 - UP * h * 0.16, 0.076, VEIN, 0.77)
		_line(out, pos + side * 0.33 + UP * 0.08, pos - side * 0.33 + UP * 0.08, 0.125, DEEP, 0.4)
	else:
		# A dense red ridge with sloping facets and swept icy tips.
		for i in range(-2, 3):
			var origin := pos + side * i * 0.147
			var height := h * (1.0 - absf(i) * 0.169)
			var top := origin + side * 0.041 + UP * height
			_line(out, origin + UP * 0.077, top, 0.172, RUBY[(i + 2) % 3], 0.3)
			_line(out, origin - d * 0.109 + UP * 0.09, top - d * 0.109, 0.046, VEIN, 0.74)
			_line(out, top, top - d * 0.109 + UP * 0.085, 0.087, WHITE, 0.81)
		out.append(VoxelShape.cube(pos + UP * h * (0.51 + 0.06 * sin(t * 2.0)) - d * 0.102, 0.127, ROSE, 0.97))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t: float = 0.0 if calm else c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	var cold: bool = c.chill
	for post: Dictionary in c.posts:
		var h := float(c.cfg.wall_h) * (0.16 + 0.84 * smoothstep(0.0, float(c.cfg.arm_s), c.age))
		_gate(out, post.at, d, h, cold, t)
	if not c.crest.is_empty():
		var fan: bool = c.crest.fan
		var half := deg_to_rad(float(c.cfg.fan_deg)) if fan else PI
		var count := 11 if fan else 18
		for i in count:
			var dir := d.rotated(UP, lerpf(-half, half, i / float(count - 1 if fan else count)))
			var pos: Vector3 = c.crest.a + dir * float(c.crest.front) + UP * sin(i * 2.87) * 0.17
			_crystal(out, pos - dir * 0.33, dir, 0.37, 0.087, cold, t)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.091), 1, 208)
		for i in n:
			var u := (i + fposmod(t * 21.0, 1.0)) / n
			var p := a.lerp(b, u)
			out.append(VoxelShape.cube(p, 0.116, COLD if cold else VEIN, 0.67))
			if i % 3 == 0:
				out.append(VoxelShape.cube(p + side * sin(t * 9.0 - i) * 0.081, 0.06, WINE if cold else WHITE, 0.85))
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.077
		for i in 6:
			var dir := d.rotated(UP, i * TAU / 6.0)
			var tip := at + dir * float(c.trap.r) * 0.82
			_line(out, at, tip, 0.086, VEIN if cold else WINE, 0.43)
			_crystal(out, tip, (UP * 0.76 - dir).normalized(), 0.33, 0.103, cold, t)
			for s: float in [-1.0, 1.0]:
				_line(out, at.lerp(tip, 0.33), at.lerp(tip, 0.68) + dir.cross(UP) * s * 0.19, 0.074, COLD if cold else ROSE, 0.65)
	if c.spire.is_finite():
		var rise := 0.07 + smoothstep(0.0, float(c.cfg.raise_s), c.age)
		_crystal(out, c.spire, UP, 1.98 * rise, 0.34, cold, t)
		for i in 5:
			var dir := d.rotated(UP, TAU * i / 5.0)
			_crystal(out, c.spire + dir * 0.27, (dir * 0.64 + UP).normalized(), 1.17 * rise, 0.174, cold, t)
	for s: Dictionary in c.shards:
		_line(out, s.a, s.b, 0.081, WHITE if cold else ROSE, 0.74)
	for e: Dictionary in c.etches:
		if not is_instance_valid(e.p) or e.p.missing or e.p.severed:
			continue
		var p: VoxelPart = e.p
		var local: Vector3 = e.local
		var scale := 1.0 - smoothstep(0.0, float(c.cfg.etch_s), float(c.age) - float(e.born))
		for i in range(-3, 4):
			var rim := local + local.normalized() * 0.045 + Vector3(i * 0.025, i * 0.018, sin(i * 1.72) * 0.022)
			out.append(VoxelShape.cube(p.to_global(rim), 0.055 * scale, COLD if i % 2 else WHITE, 0.73))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var body: VoxelPart = c.source.torso
		for i in 10:
			var radial := Vector3.RIGHT.rotated(UP, TAU * i / 10.0)
			var pos := body.to_global(radial * 0.239 - UP * 0.187)
			_crystal(out, pos, (body.global_basis * (radial * 0.31 + UP)).normalized(), 0.39, 0.124, cold, t)


static func seals(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	for batch: Dictionary in c.seals.values():
		var cracked := float(batch.crack) >= 0.0
		for cut: Dictionary in batch.cuts:
			if not is_instance_valid(cut.p) or cut.p.severed or cut.p.missing:
				continue
			var p: VoxelPart = cut.p
			var at := p.to_global(cut.local)
			var radial := (at - p.global_position).normalized()
			if radial.is_zero_approx():
				radial = -c.flat_aim()
			at += radial * 0.061
			var line := radial.cross(UP).normalized()
			if line.is_zero_approx():
				line = Vector3.RIGHT
			for i in range(-3, 4):
				var heel := at + line * i * 0.032 + UP * sin(i * 1.72) * 0.035
				out.append(VoxelShape.cube(heel, float(c.cfg.seal_m), VEIN if cracked else WINE, 0.52))
				if not cracked:
					out.append(VoxelShape.cube(heel + UP * 0.038, 0.037, WHITE if i % 2 else COLD, 0.86))
				elif i % 2 == 0:
					var k := 0.45 if calm else fposmod((float(c.age) - float(batch.crack)) * 2.9 + i * 0.11, 1.0)
					out.append(VoxelShape.cube(heel - UP * k * 0.41, 0.051 - k * 0.023, ROSE, 0.44))


static func glows(c: Node) -> Array:
	if not c.posts.is_empty():
		return [{"at": c.posts[c.posts.size() >> 1].at + UP, "c": COLD if c.chill else VEIN, "e": 1.91, "r": 2.83}]
	if c.spire.is_finite():
		return [{"at": c.spire + UP, "c": COLD if c.chill else VEIN, "e": 1.64, "r": 2.46}]
	return []
