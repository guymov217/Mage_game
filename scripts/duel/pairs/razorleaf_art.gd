extends RefCounted
## Fiddleheads open into saws. Each tooth is a curved silver margin
## on a green leaf. Backing off draws the blades down against the limb.
const UP := Vector3.UP
const STEM := Color("17644a")
const VEIN := Color("84cc50")
const MINT := Color("95f6b3")
const SILVER := Color("e3fff9")
const WOOD := Color("483527")
const ROSE := Color("ff8197")


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [VEIN, SILVER], "cold": [STEM, MINT],
		"fill": 0.064, "size": 0.041, "climb_s": 0.15, "burn_s": 0.18, "linger_s": 0.28, "emit": 0.88, "top": 0.67}


static func _frond(out: Array, at: Vector3, d: Vector3, face: Vector3, length: float, pinch := 0.0) -> void:
	var width := length * 0.18
	var up := face.slide(d).normalized()
	if up.is_zero_approx():
		up = d.cross(Vector3.RIGHT).normalized()
	for i in 7:
		var u := i / 6.0
		var bend := sin(u * PI * 1.2)
		var tip := at + (d * u + up * bend * 0.22) * length
		var tooth := width * (1.05 - u * 0.45)
		out.append(VoxelShape.cube(tip, tooth * 1.34, STEM.lerp(MINT, u), 0.31))
		if i in [1, 3, 5]:
			out.append(VoxelShape.cube(tip - up * width, tooth, VEIN, 0.41))
		if i >= 2:
			var bright := tip + up * tooth * (1.13 if i % 2 == 0 else 0.73)
			out.append(VoxelShape.cube(bright, tooth, SILVER.lerp(ROSE, pinch), 1.17, 1.0, 0.94))


static func flying(t: float, _speed: float, r: float, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	for i in 4:
		var d := Vector3.RIGHT.rotated(Vector3.FORWARD, t * 6.7 + i * PI / 2.0)
		_frond(out, Vector3.ZERO, (d * 0.74 + Vector3.BACK).normalized(), d, r * 2.0)
		out.append(VoxelShape.cube(d * r * 0.29, r * 0.61, VEIN, 0.27))
	out.append(VoxelShape.cube(Vector3.FORWARD * r * 0.45, r * 0.64, SILVER, 0.98))
	return out


static func _coil(out: Array, q: Dictionary, age: float, t: float) -> void:
	if not is_instance_valid(q.p) or q.p.severed or q.p.missing:
		return
	var p: VoxelPart = q.p
	var k := float(q.tight)
	var frame := p.global_transform.orthonormalized()
	var turns := 1.54 + k * 0.39
	var radius := maxf(p.half_ext.x, p.half_ext.z) + lerpf(0.086, 0.023, k)
	var high := minf(p.half_ext.y, 0.32)
	var n := clampi(ceili(radius * 130.0), 25, 60)
	var progress := clampf((age - float(q.born)) / 0.165, 0.0, 1.0)
	if progress >= 1.0 and not (q.toward as Vector3).is_zero_approx():
		var stem: Vector3 = q.toward
		var tip := p.global_position + stem * radius
		_frond(out, tip, (stem + UP * 0.36).normalized(), UP, 0.28, k)
		_frond(out, tip, (stem - UP * 0.36).normalized(), -UP, 0.28, k)
	for i in ceili(n * progress):
		var u := i / float(n)
		var dir := Vector3.RIGHT.rotated(UP, TAU * u * turns + sin(t * 5.0) * 0.13)
		var at := frame * (dir * radius + UP * lerpf(-high, high, u))
		out.append(VoxelShape.cube(at, 0.066, STEM if i % 3 else VEIN, 0.38))
		if i % 4 == 0:
			var edge := (dir.cross(UP) + dir * (0.77 - 0.68 * k)).normalized()
			_frond(out, at, frame.basis * edge, frame.basis * -dir, 0.19, k)


static func _vine(out: Array, a: Vector3, b: Vector3, right: Vector3, t: float, thick := 0.075) -> void:
	var n := clampi(ceili(a.distance_to(b) / thick), 3, 196)
	for i in n + 1:
		var u := float(i) / n
		var at := a.lerp(b, u) + right * sin(u * PI) * sin(u * TAU * 1.6 + t * 3.0) * thick * 1.5
		out.append(VoxelShape.cube(at, thick * 1.18, VEIN if i % 3 else STEM, 0.25))
		if i % 5 == 3:
			var d := right if i % 2 else -right
			_frond(out, at, (d + UP * 0.45).normalized(), UP, thick * 3.6)


static func _palm(out: Array, p: Vector3, d: Vector3, ht: float, t: float, tree: bool) -> void:
	var stem := d.cross(UP)
	for j in 14:
		var u := j / 13.0
		var a := p + UP * u * ht + stem * (u * u * sin(t * 1.9 + p.x) * 0.08)
		out.append(VoxelShape.cube(a, (0.162 if tree else 0.14) * (1.15 - u * 0.42), WOOD if u < 0.35 else STEM, 0.21))
		if j in [3, 7, 10, 13]:
			for side: int in [-1, 1]:
				var dir := stem * side + UP * lerpf(0.16, 1.1, u * u) + d * sin(j * 2.4) * 0.37
				_frond(out, a, dir.normalized(), UP, (0.66 if tree else 0.44) * (1.15 - absf(u - 0.7)))
	if tree:
		for i in 5:
			var dir := d.rotated(UP, TAU * i / 5.0)
			_frond(out, p + UP * ht, (dir + UP * 0.25).normalized(), UP, 0.64)
			_vine(out, p + UP * 0.36, p + dir * 0.77 + UP * 0.07, dir.cross(UP), t, 0.087)


static func paint(c: Node, out: Array) -> void:
	var still: bool = is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t: float = 0.0 if still else c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for q: Dictionary in c.coils.values():
		_coil(out, q, c.age, t)
	if not c.lash.is_empty():
		_vine(out, c.lash.from, c.lash.to, side, t)
	for i in c.hedge.size():
		var h := float(c.cfg.wall_high_m) * (0.86 if i % 2 == 0 else 0.48)
		_palm(out, c.hedge[i], d, h, t, false)
	if c.sapling.is_finite():
		var u := smoothstep(0.0, float(c.cfg.tree_s), c.age)
		_palm(out, c.sapling, d, 1.58 * u, t, true)
	if c.ring_at.is_finite() and c.age < 0.28:
		var r := float(c.spec.radius_m) * minf(1.0, c.age / 0.25)
		for i in 12:
			var dir := d.rotated(UP, TAU * i / 12.0)
			var foot: Vector3 = c.ring_at + dir * 0.23 + UP * 0.097
			_vine(out, foot, foot + dir * r, dir.cross(UP), t, 0.099)
	if not c.trap.is_empty():
		var p: Vector3 = c.trap.at + UP * 0.049
		var open := smoothstep(0.0, float(c.cfg.arm_s), c.age)
		for i in 7:
			var dir := d.rotated(UP, i * TAU / 7.0)
			var tip := p + dir * float(c.trap.r) * (0.8 if i % 2 == 0 else 0.6)
			_vine(out, p, tip, dir.cross(UP), t, 0.072)
			_frond(out, tip, (-dir + UP * (0.24 + open * 0.43)).normalized(), UP, 0.4)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var body: VoxelPart = c.source.torso
		for i in 10:
			var radial := Vector3.RIGHT.rotated(UP, i * TAU / 10.0)
			var from := body.to_global(radial * 0.23 + UP * 0.094)
			var down := body.global_basis * (radial * 0.42 - UP).normalized()
			_frond(out, from, down, body.global_basis * radial, 0.34 if c._ward_skin else 0.51)
	for s: Dictionary in c.snips:
		var u := clampf((c.age - float(s.born)) / 0.32, 0.0, 1.0)
		if s.has("from"):
			_vine(out, s.from, s.at, side, t)
		for j in [-1, 1]:
			var dir := (UP + side * float(j) * (1.0 - u * 1.5)).normalized()
			_frond(out, s.at - UP * 0.22, dir, side * -j, 0.49)


static func glows(c: Node) -> Array:
	var out := []
	for q: Dictionary in c.coils.values():
		if is_instance_valid(q.p):
			out.append({"at": q.p.global_position, "c": MINT.lerp(ROSE, q.tight), "r": 0.9, "e": 0.62})
	if c.sapling.is_finite():
		out.append({"at": c.sapling + UP, "c": MINT, "r": 2.7, "e": 1.5})
	return out
