extends RefCounted
## A pointed seed under a split husk. Burnt terrain is a spray of
## broken, ash-grey scales. The heat crawls inwards until the tips
## burst out in pairs from each crack, unfolding into broad leaves.
const Stitch := preload("res://scripts/duel/pairs/cautery_art.gd")
const UP := Vector3.UP
const WHITE := Color("edffad")
const LIME := Color("94f84e")
const TEAL := Color("28be84")
const SHELL := Color("256557")
const HOT := Color("fc8840")
const PEAT := Color("533343")
const ASH := Color("ac9294")
const COAL := Color("312439")
const POD := [WHITE, LIME, TEAL, SHELL]
const EMBER := [Color("ffdf64"), HOT, Color("d44a24"), PEAT]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":[HOT, LIME, TEAL], "cold":[ASH, COAL], "size":0.059, "fill":0.13,
		"climb_s":0.11, "burn_s":0.21, "linger_s":0.47, "emit":0.69, "top":0.59}


static func knot() -> Dictionary:
	return {"colors":[SHELL, TEAL, LIME, WHITE], "width_m":0.067, "turns":1.24, "bulk":1.31,
		"wrap_s":0.1, "emit":0.4, "strands":3}


static func ball(t: float, speed: float, charred: bool) -> Array:
	var out := []
	var spin := t * minf(9.0, speed * 0.38)
	var k := 0.54 if charred else 1.0
	for i in 8:
		var u := float(i) / 7.0
		var a := Vector3.BACK * (u - 0.44) * 0.51 * k
		var r := k * (0.051 + 0.118 * sin(u * PI))
		out.append(VoxelShape.cube(a, r * 1.4, HOT if charred else LIME, 0.84))
		for j in 4:
			var side := Vector3.RIGHT.rotated(Vector3.BACK, j * PI * 0.5 + spin + u * 1.4)
			var b := a + r * side
			out.append(VoxelShape.cube(b, k * 0.081, PEAT if charred else (TEAL if i < 6 else SHELL), 0.29))
			if i == 6 and j % 2 == 0:
				Stitch.line(out, b, b + (side * 0.17 + Vector3.BACK * 0.27) * k, 0.069, HOT if charred else WHITE, 0.73)
	return out


static func _sprig(out: Array, a: Vector3, side: Vector3, k: float, t: float, pale := false) -> void:
	var joint := a + (UP * 0.34 + side * 0.11) * k
	var tip := joint + (UP * 0.42 + side * (0.09 + 0.052 * sin(t))) * k
	var w := 0.093 * minf(1.0, k + 0.24)
	Stitch.line(out, a, joint, w, SHELL)
	Stitch.line(out, joint, tip, w, TEAL, 0.29)
	for sign_: float in [-1.0, 1.0]:
		var left := side.cross(UP) * sign_
		var far := (left * 0.41 + UP * (0.22 - 0.08 * sign_)) * k
		for i in 5:
			var u := float(i) / 4.0
			var p := joint + far * u + UP * 0.1 * k * sin(PI * u)
			out.append(VoxelShape.cube(p, w * (0.72 + sin(PI * u) * 0.71), LIME if pale or i > 2 else TEAL, 0.46))
	out.append(VoxelShape.cube(tip, w * 1.41, WHITE if pale else LIME, 0.96))


static func _bed(out: Array, q: Dictionary, age: float, t: float, k: int) -> void:
	var heat := clampf((age - float(q.born)) / (float(q.due) - float(q.born)), 0.0, 1.0)
	var shoot := clampf((age - float(q.due)) / 0.22, 0.0, 1.0)
	var at: Vector3 = q.at + UP * 0.044
	var count := 7 if q.kind in ["tree", "pod", "trap", "coat"] else 4
	for j in count:
		var d := Vector3.RIGHT.rotated(UP, j * 2.4 + k * 0.87)
		var len_ := float(q.r) * (0.87 + 0.12 * sin(float(j) + 2.4))
		for i in 6:
			var u := (i + 1) / 6.0
			var p := at + d * u * len_ + d.cross(UP) * 0.094 * sin(u * 7.2 + j)
			var size := 0.16 + 0.049 * sin(k + j + u * 9.8)
			var col := ASH if (j + i) % 3 == 1 else COAL
			var live := absf(heat + u - 1.06) < 0.14
			out.append(VoxelShape.cube(p, size, (LIME if heat > 0.7 else HOT) if live else col, 0.74 if live else 0.055))
			if i == 3 and heat < 0.18:
				Stitch.flame(out, p, 0.118, t + j)
		var root := at + d * len_ * 0.65
		if q.sprouted:
			_sprig(out, root, d, 0.22 + 0.83 * shoot, t + j, true)
		elif heat > 0.63:
			var height := (heat - 0.63) * 0.46
			Stitch.line(out, root, root + UP * height, 0.081, LIME, 0.76)
	if q.kind == "tree":
		Stitch.line(out, at, at + UP * 0.33, 0.226, COAL)


static func draw(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (1.6 if calm else 5.4)
	var k := 0
	for q: Dictionary in c.beds:
		_bed(out, q, c.age, t, k)
		k += 1
	for q: Dictionary in c.pods:
		var arm := float(c.cfg.arm_s)
		var time_left := maxf(0.0, 1.0 - (float(c.age) - arm) / float(c.cfg.hedge_s))
		var height := (1.94 if q.kind == "tree" else 1.2) * clampf(float(c.age) / arm, 0.19, 1.0)
		var side := Vector3.RIGHT.rotated(UP, (q.at as Vector3).z)
		if c.age < arm:
			_sprig(out, q.at, side, height, t)
		else:
			var a: Vector3 = q.at + UP * 0.072
			var tip := a + UP * height * time_left
			Stitch.line(out, a, tip, 0.12, COAL)
			for sign_: float in [-1.0, 1.0]:
				var b := tip + (side * 0.31 * sign_ - UP * 0.24) * time_left
				Stitch.line(out, tip, b, 0.11, PEAT)
				Stitch.flame(out, b, 0.12, t + sign_)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var dir: Vector3 = c.jet.dir
		var n := clampi(ceili(a.distance_to(b) / 0.087), 1, 184)
		for i in n:
			var u := float(i) / n
			var p := a.lerp(b, u) - UP * 0.38 * sin(u * PI)
			out.append(VoxelShape.cube(p, 0.1, TEAL if i % 5 == 0 else HOT, 0.67))
			if i % 5 == 0:
				var side := dir.cross(UP).normalized().rotated(dir, t + i * 0.41)
				Stitch.line(out, p, p + (side - dir * 0.7) * 0.14, 0.062, LIME, 0.66)
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.051
		for j in 5:
			var d := Vector3.RIGHT.rotated(UP, j * TAU / 5)
			var p := at + d * 0.74
			Stitch.line(out, at + d * 0.13, p, 0.081, TEAL)
			Stitch.line(out, p, at + d.rotated(UP, 0.39) * 0.42, 0.092, LIME, 0.31)
		if c.age > c.trap.arm:
			Stitch.flame(out, at, 0.118, t)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var body: VoxelPart = c.source.torso
		for j in 10:
			var d := Vector3.RIGHT.rotated(UP, TAU * j / 10.0)
			var pod := body.to_global(d * 0.3 + UP * 0.084)
			var drop := pod - UP * (0.19 + 0.073 * sin(j + t))
			Stitch.line(out, pod, drop, 0.061, TEAL, 0.44)
			out.append(VoxelShape.cube(drop, 0.087, HOT, 0.81))
