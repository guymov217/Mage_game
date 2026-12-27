extends RefCounted
## Glossy burgundy blood, an amber seam under a cool shell. Bubbles
## stay on the same material points as an arm turns or a wizard rolls.
const Draw := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const DEEP := Color("541938")
const RED := Color("a61745")
const ROSE := Color("f44764")
const PINK := [Color("ffc9b5"), Color("ff8096"), Color("f2a8b5")]
const HOT := Color("ffae49")
const SYRUP := [DEEP, RED, ROSE, HOT]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[RED, HOT, ROSE], "cold":[DEEP, RED], "size":0.063,
		"fill":0.17, "climb_s":0.13, "burn_s":0.18, "linger_s":0.56, "emit":0.33, "top":0.76}


static func dart(t: float, speed: float) -> Array:
	var out := []
	for i in 14:
		var u := float(i) / 13
		var p := Vector3.BACK * (1.16 * u - 0.21)
		var wide := 0.061 + 0.077 * sin(sqrt(u) * PI)
		out.append(VoxelShape.cube(p, wide * 1.4, HOT, 0.83))
		for j in 3:
			var d := Vector3.RIGHT.rotated(Vector3.BACK, t * 4.3 + TAU * j / 3.0 + u * 2.8)
			out.append(VoxelShape.cube(p + d * wide, wide * 0.91, DEEP if j == 0 else RED, 0.08, 1.0, 0.96))
	for i in 8:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, i * 2.41)
		var u := fposmod(t * speed * 0.17 + i * 0.13, 1.0)
		out.append(VoxelShape.cube(d * (0.16 + u * 0.17) + Vector3.BACK * u * 1.15, 0.063, PINK[i % 3], 0.48))
	return out


static func _bubbles(out: Array, a: Vector3, t: float, k: float) -> void:
	for j in 5:
		var u := fposmod(float(j) * 0.2 + t * 0.213, 1.0)
		var side := Vector3.RIGHT.rotated(UP, j * 2.4 + u * 1.36)
		var p := a + (side * (0.068 + u * 0.173) + UP * u * 0.61) * k
		out.append(VoxelShape.cube(p, (0.091 - u * 0.067) * k, PINK[j % 3], 0.41))
		if u < 0.22:
			out.append(VoxelShape.cube(a + side * 0.092 * k, 0.097 * k, HOT, 0.47, 1.0, 0.86))


static func _stain(out: Array, p: VoxelPart, lp: Vector3, t: float) -> void:
	var extent := p.half_ext
	var normal := lp.normalized()
	if normal.is_zero_approx():
		normal = Vector3.FORWARD
	var contact := p.to_global(lp + normal * 0.031)
	for i in 9:
		var d := Vector3.RIGHT.rotated(Vector3.BACK, 2.39 * i)
		var local := (lp + d * (0.024 + i * 0.017)).clamp(-extent, extent)
		var a := p.to_global(local + normal * 0.041)
		var w := 0.056 + 0.016 * sin(t + i * 2.8)
		out.append(VoxelShape.cube(a, w, HOT if i % 4 == 0 else ROSE, 0.27, 1.0, 0.94))
	_bubbles(out, contact, t, 0.82)


static func _spout(out: Array, at: Vector3, t: float, k: float, post: bool) -> void:
	var r := 1.02 if post else 0.42
	for j in 5:
		var d := Vector3.RIGHT.rotated(UP, j * 2.4)
		var high := (2.17 if post else 1.32) * (0.88 + 0.16 * sin(t + j))
		for i in 13:
			var u := i / 12.0
			var a := at + d * r * u + UP * (0.073 + 4.0 * u * (1.0 - u) * high * k)
			var col := HOT if i == 6 or j == 2 else (RED if j % 2 else DEEP)
			out.append(VoxelShape.cube(a, 0.147 - u * 0.049, col, 0.52 if col == HOT else 0.1, 1.0, 0.89))
			if i == 6 and j % 2:
				_bubbles(out, a, t + j, 1.03)
		Draw.line(out, at + UP * 0.054, at + d * (r + 0.30) + UP * 0.054, 0.104, ROSE, 0.32)


static func draw(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (2.3 if calm else 6.52)
	for q: Dictionary in c.patches:
		for limb: Variant in q.parts:
			if is_instance_valid(limb):
				_stain(out, limb, q.parts[limb], t)
	for q: Dictionary in c.line:
		_spout(out, q.at, t + (q.at as Vector3).z, clampf(c.age / float(c.cfg.arm_s), 0.08, 1.0), q.post)
	for q: Dictionary in c.flashes:
		var u := clampf((float(c.age) - float(q.born)) / 0.44, 0.0, 1.0)
		var n := 7 if q.cone else 20
		for j in n:
			var angle := lerpf(-0.35, 0.35, float(j) / (n - 1)) if q.cone else TAU * j / n
			var dir := (q.dir as Vector3).rotated(UP, angle)
			var rim: Vector3 = q.at + dir * u * float(q.r)
			var height := 0.55 if c.spec.form == "nova" else 0.98 + sin(j * 2.4) * 0.56
			var crest := rim + UP * sin(u * PI) * height
			Draw.line(out, rim - dir * 0.31, crest, 0.103, RED, 0.31)
			_bubbles(out, crest, t + j, 0.92)
	if not c.trap.is_empty():
		for i in 6:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 6)
			var a: Vector3 = c.trap.at + UP * 0.055
			var b := a + d * (0.68 + 0.16 * sin(2.81 * i))
			Draw.line(out, a, b, 0.128, DEEP)
			Draw.line(out, b, b - d * 0.17 + d.cross(UP) * 0.32, 0.107, ROSE, 0.41)
			if c.age > c.trap.arm:
				_bubbles(out, b, t + i, 0.62)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var dir: Vector3 = c.jet.dir
		var n := clampi(ceili(a.distance_to(b) / 0.089), 1, 182)
		for i in n:
			var u := float(i) / n
			var p := a.lerp(b, u) - UP * 0.099 * sin(u * PI)
			var d := dir.cross(UP).normalized().rotated(dir, t + u * 11.8)
			out.append(VoxelShape.cube(p, 0.111, HOT, 0.73))
			out.append(VoxelShape.cube(p + d * 0.097, 0.116, RED, 0.14, 1.0, 0.88))
			if i % 9 == 0:
				_bubbles(out, p, t + i, 0.67)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for j in 10:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 10)
			var a: Vector3 = c.source.torso.to_global(d * 0.321 + UP * 0.12)
			var b := a - UP * (0.28 + 0.1 * cos(t + j))
			Draw.line(out, a, b, 0.068, ROSE if j % 2 else RED, 0.25)
			_bubbles(out, a, t + j, 0.62)
