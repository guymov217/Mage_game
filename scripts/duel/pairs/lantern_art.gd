extends RefCounted
## Open lilac ribs, copper suspension, a pale glass lid and an orange
## wick. Falling coals trace a straight vertical line beneath the wick.
const SILK := Color("e6d8ff")
const GLASS := Color("a284ec")
const SHADE := Color("67469f")
const FIRE := Color("ff7928")
const HONEY := Color("fff1ad")
const COPPER := Color("b55b25")
const COAL := Color("69232c")
const UP := Vector3.UP


static func _wick(out: Array, p: Vector3, t: float, scale: float, n: int) -> void:
	for i in n:
		var u := i / float(n)
		var s := sin(u * 4.5 + t * 12.0)
		var a := p + UP * u * scale + Vector3(s, 0.0, cos(t * 14.0 - u * 4.0)) * u * scale * 0.14
		var w := scale * (1.0 - 0.8 * u) * 0.43
		out.append(VoxelShape.cube(a, w, FIRE.lerp(HONEY, u), 1.44 + 0.55 * s))
		if i < n / 2:
			out.append(VoxelShape.cube(a + Vector3.RIGHT * w * 0.58, w * 0.72, HONEY, 1.98))


static func _orb(c: Node, out: Array, s: Dictionary) -> void:
	var t: float = c.age + float(s.seed)
	var r := float(c.cfg.orb_m)
	var drift := sin(t * 3.5) * float(c.cfg.wander_m) * (0.18 if s.mode == "sail" else 0.78)
	var p: Vector3 = s.at + UP * drift
	var tilt := Vector3.FORWARD.rotated(UP, t * 1.23)
	var crown := (UP + tilt * sin(t * 3.15) * 0.14).normalized()
	var right := tilt.slide(crown).normalized()
	# A crown and foot of faceted violet glass enclose a bright core.
	for i in 6:
		var d := right.rotated(crown, TAU * i / 6.0)
		for j in 11:
			var u := j / 10.0
			var h := (u - 0.5) * 1.83
			var span := r * (0.46 + 0.43 * sin(PI * u))
			var q := p + crown * r * h + d.rotated(crown, sin(u * PI) * 0.16) * span
			var glint := pow(maxf(0.0, cos(6.3 * u - t * 4.5 + i)), 4.0)
			var col := GLASS.lerp(SILK, glint)
			if j in [0, 1, 9, 10]:
				col = COPPER if j in [0, 10] else SHADE
			out.append(VoxelShape.cube(q, r * (0.28 if j in [0, 10] else 0.185), col, 0.47 + glint))
			if i % 2 == 0 and j == 5:
				out.append(VoxelShape.cube(q + d * r * 0.13, r * 0.22, SILK, 1.45))
		for sign_ in [-1.0, 1.0]:
			var cap := p + crown * r * 0.98 * float(sign_)
			out.append(VoxelShape.cube(cap + d * r * 0.26, 0.087, SILK, 0.68))
	for j in 10:
		var u := PI * j / 9.0
		var q := p + crown * r * (1.04 + sin(u) * 0.45) + right * r * cos(u) * 0.36
		out.append(VoxelShape.cube(q, 0.053, COPPER.lerp(HONEY, 0.24), 0.44))
	_wick(out, p - UP * r * 0.49, t, r * 1.36, 10)
	_wick(out, p + right * r * 0.31 - UP * r * 0.38, t + 0.24, r * 0.92, 7)
	var drip := clampf(1.0 - (float(s.next) - float(c.age)) / Tuning.f("combo.lantern.drip_s"), 0.0, 1.0)
	if s.mode not in ["sail", "fan"]:
		out.append(VoxelShape.cube(p - crown * r * (1.07 + 0.23 * drip), 0.061 + drip * 0.044, HONEY, 1.59))
	if s.mode in ["sail", "tow", "wind", "chase"]:
		var way := (s.vel as Vector3).normalized()
		if way.is_zero_approx():
			way = c.flat_aim()
		for i in 12:
			var u := fposmod(t * 2.63 + i / 12.0, 1.0)
			var at := p - way * (r + u * 0.64) + right.rotated(way, i * 2.4) * r * u
			out.append(VoxelShape.cube(at, 0.067 * (1.0 - u), SILK if i % 2 else FIRE, 1.14))


static func _hearth(c: Node, out: Array, s: Dictionary) -> void:
	var r := Tuning.f("combo.lantern.patch_m")
	var t: float = c.age
	var fade := clampf((float(s.ends) - t) * 4.7, 0.0, 1.0)
	for i in 6:
		var d := Vector3.RIGHT.rotated(UP, i * 2.4)
		var span := r * (0.46 + 0.43 * absf(sin(i * 1.71)))
		for j in 6:
			var u := float(j) / 6.0
			var at: Vector3 = s.at + d.rotated(UP, sin(u * 7.0) * 0.21) * span * u + UP * 0.04
			out.append(VoxelShape.cube(at, 0.093 * fade, COAL if j % 2 else COPPER, 0.57))
			if j == 3:
				_wick(out, at, t + i, fade * (0.16 + 0.19 * absf(sin(i + t * 4.3))), 5)


static func paint(c: Node, out: Array) -> void:
	for s: Dictionary in c.motes:
		_orb(c, out, s)
	for s: Dictionary in c.coals:
		var tail := minf(0.28, (float(c.age) - float(s.born)) * 3.2)
		for i in 5:
			out.append(VoxelShape.cube(s.at + UP * tail * i * 0.2, 0.093 - 0.012 * i, HONEY if i == 0 else FIRE, 1.82))
	for s: Dictionary in c.patches:
		_hearth(c, out, s)
	if not c.ray.is_empty() and not c.motes.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.motes.front().at
		var n := clampi(ceili(a.distance_to(b) / 0.088), 1, 162)
		for i in n:
			var u := float(i) / n
			var q := a.lerp(b, u) - UP * sin(PI * u) * 0.14
			out.append(VoxelShape.cube(q, 0.05 if i % 3 else 0.078, SILK if i % 4 else HONEY, 1.05))
	if not c.trap.is_empty():
		# A hairpin above the door and its faint reflection at the foot.
		var base: Vector3 = c.trap.at + UP * 0.061
		var side: Vector3 = c.flat_aim().cross(UP)
		for i in 2:
			var at := base + UP * i * 2.12
			for j in range(-8, 9):
				var u := j / 8.0
				var q := at + side * u * 0.34 + UP * absf(u) * 0.18 * i
				out.append(VoxelShape.cube(q, 0.064 - absf(u) * 0.027, GLASS if j % 3 else HONEY, 0.71))


static func glows(c: Node) -> Array:
	var out := []
	for mote: Dictionary in c.motes:
		out.append({"at": mote.at, "e": 1.89, "r": Tuning.f("combo.lantern.light_m"), "c": HONEY})
	return out
