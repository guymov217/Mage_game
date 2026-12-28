extends RefCounted
## Distinct flight silhouettes and a visible fixed footprint before
## each falling object. Warm ceramic faults vs cold white foam.
const UP := Vector3.UP
const ORE := [Color("462634"), Color("926443"), Color("d48d53")]
const SEA := [Color("15345f"), Color("197db5"), Color("77dcef")]
const RIFT := Color("381b58")
const GEM := Color("c694ff")
const FROST := Color("c7f8ff")
const SUN := Color("ffbf65")
const ROSE := Color("dd6643")


static func foam(w: bool) -> Array:
	return [FROST, SEA[2], SEA[1]] if w else [SUN, ROSE, ORE[1]]


static func release(a: String, b: String) -> Dictionary:
	var w := "water" in [a, b]
	return {"chunks": SEA if w else ORE, "sparks":foam(w), "shape":"block", "n":14, "light":FROST if w else SUN}


static func coating(w: bool, frozen: bool) -> Dictionary:
	return {"kind":"plaster", "colors":[GEM, FROST] if frozen else (SEA if w else ORE),
		"cold":foam(w), "emit":0.68, "fill":0.11, "size":0.054,
		"climb_s":0.11, "burn_s":0.26, "linger_s":0.42, "top":0.55}


static func body(out: Array, a: Vector3, r: float, t: float, w: bool, frozen: bool) -> void:
	var s := r * 0.41
	var palette := SEA if w else ORE
	var scale_ := 1.0 + sin(t * 8.24) * 0.083 if w and not frozen else 1.0
	for i in range(-2, 3):
		for j in range(-2, 3):
			for k in range(-2, 3):
				var d := i * i + j * j + k * k
				if d < 2 or (d > 6 and not frozen):
					continue
				var normal := Vector3(i / scale_, j * scale_, k / scale_)
				if not frozen:
					normal = normal.rotated(UP, t * (1.76 if w else 2.6))
				var seam := (i * 7 + j * 4 - k + 29) % 6 == 0
				var c: Color = palette[clampi(j + 1, 0, 2)]
				if frozen:
					c = FROST if absi(j) == 2 or seam else Color("89bbe9")
				elif seam:
					c = FROST if w else SUN
				var shingle := s * (1.03 if w or frozen else (1.18 if not seam else 0.84))
				out.append(VoxelShape.cube(a + normal * s, shingle, c, 1.47 if seam else 0.27, 0.92, 1.0 if w else 0.29))
	for i in 11:
		var u := fposmod(t * 2.09 + i / 11.0, 1.0)
		var spiral := Vector3.RIGHT.rotated(UP, i * 2.76 + t * 2.17)
		var at := a + spiral * r * (0.74 + u * 0.49) + UP * u * r * 1.92
		out.append(VoxelShape.cube(at, s * (0.62 - u * 0.4), FROST if w else SUN, 1.61))


static func flight(t: float, _speed: float, w: bool) -> Array:
	var out := []
	body(out, Vector3.ZERO, 0.176, t, w, false)
	for j in (3 if w else 2):
		for i in 13:
			var u := fposmod(t * 3.1 + i / 13.0, 1.0)
			var axis := Vector3.RIGHT.rotated(Vector3.FORWARD, j * 2.09 + u * 4.7 - t * 5.1)
			var at := Vector3.BACK * u * (1.18 if w else 0.86) + axis * (0.14 + sin(u * 4.1) * 0.07)
			out.append(VoxelShape.cube(at, 0.072 * (1.0 - u * 0.68), FROST if w else GEM, 1.28))
	return out


static func _sign(out: Array, a: Vector3, r: float, u: float, color: Color, sky: bool) -> void:
	var n := 34 if sky else 23
	for i in n:
		var d := Vector3.RIGHT.rotated(UP, TAU * i / n)
		var tick := i % 5 == 0
		var p := a + d * r
		out.append(VoxelShape.cube(p + UP * 0.073, 0.085 if tick else 0.062, color, 0.61 + u * 1.27))
		if sky:
			for j in 3:
				var inner := a + d * r * (0.16 + j * 0.29)
				out.append(VoxelShape.cube(inner - UP * 0.047, minf(0.26, r * 0.26), RIFT.darkened(0.62 * u), 0.12))
		if tick:
			out.append(VoxelShape.cube(p + UP * (0.1 + u * 0.19), 0.084, GEM, 1.32))


static func _mark(c: Node, q: Dictionary, out: Array) -> void:
	var t := float(c.age)
	var u := clampf((t - float(q.born)) / maxf(0.001, float(q.due) - float(q.born)), 0.0, 1.0)
	var rim := FROST if c.wet else SUN
	_sign(out, q.at, q.r, u, GEM if q.lifted else rim, c.sky)
	if not c.sky and c.spec.form == "wall":
		for i in 16:
			var dir := Vector3.RIGHT.rotated(UP, t * 7.4 + i * 0.42)
			if c.wet:
				var p: Vector3 = q.at + dir * (0.21 + 0.021 * i) + UP * (i * 0.076 + sin(t * 12.2 + i * 0.57) * 0.067)
				out.append(VoxelShape.cube(p, 0.114, FROST if i % 3 else SEA[2], 0.87))
			else:
				var side: Vector3 = c.flat_aim().cross(UP)
				var p: Vector3 = q.at + side * ((i % 4 - 1.5) * 0.173) + UP * (floorf(i / 4.0) * 0.147 + 0.09)
				out.append(VoxelShape.cube(p, 0.158, ORE[2] if i % 3 else GEM, 0.71))
	if c.sky:
		var high: Vector3 = q.at + UP * float(c.cfg.drop_m)
		for i in 24:
			var v := i / 24.0
			var crack := Vector3(v * 1.92 - 0.96, sin(v * 8.3) * 0.15, sin(v * 17.2) * 0.12)
			out.append(VoxelShape.cube(high + crack, 0.136, GEM if i % 3 else rim, 1.24))
			out.append(VoxelShape.cube(high + crack - UP * 0.11, 0.13, RIFT, 0.46))
		var a := high.lerp(q.at + UP * 0.36, u * u * u)
		if q.lifted:
			a = q.at + UP * (2.05 + sin(t * 6.42) * 0.082)
		var size := (0.27 + float(q.k) * 0.28) * (0.73 if c.spec.form in ["burst", "wall", "nova"] else 1.0)
		body(out, a, size, t, c.wet, q.frozen)
		if not c.wet and c.spec.form == "wall":
			for i in 10:
				var d := Vector3.RIGHT.rotated(UP, t * 3.4 + i * 1.67)
				var chip := a + d * 0.51 - UP * (0.29 + fposmod(t + i / 10.0, 1.0))
				out.append(VoxelShape.cube(chip, 0.172, SUN if i % 2 else ORE[2], 1.18))
		if c.wet and c.spec.form in ["wall", "raise"] and not q.lifted:
			for i in 19:
				var tail := a.lerp(high, i / 19.0)
				out.append(VoxelShape.cube(tail, size * 1.14, SEA[2 if i % 4 == 0 else 1], 0.65))
				if c.spec.form == "wall":
					var curtain: Vector3 = a.lerp(q.at, 0.56 * i / 19.0)
					out.append(VoxelShape.cube(curtain + UP * 0.11, 0.12, FROST if i % 3 else SEA[2], 0.86))
	elif c.spec.form == "raise":
		for i in 25:
			var a := Vector3.RIGHT.rotated(UP, i * 0.86 + t * 6.4)
			var height := (0.1 + i * 0.102) * sin(PI * u)
			var p: Vector3 = q.at + UP * height + a * (0.26 + height * 0.13)
			out.append(VoxelShape.cube(p, 0.19, rim if i % 3 == 0 else (SEA[1] if c.wet else ORE[1]), 0.73))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var rim := FROST if c.wet else SUN
	for q: Dictionary in c.marks:
		_mark(c, q, out)
	if not c.trap.is_empty():
		var r := float(c.trap.r) * (0.43 if t < float(c.trap.arm) else 0.23)
		for i in 14:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 14.0 + t * 0.26)
			out.append(VoxelShape.cube(c.trap.at + d * r + UP * 0.017, 0.054, rim if i % 2 else GEM, 0.44))
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 20:
			var u := i / 20.0
			var d := Vector3.RIGHT.rotated(UP, TAU * u + t * 2.41)
			var p: Vector3 = c.source.torso.global_position + d * 0.39 + UP * (0.18 * sin(12.56 * u + t))
			out.append(VoxelShape.cube(p, 0.074, rim if i % 3 else GEM, 0.92))
	if not c.jet.is_empty():
		var from: Vector3 = c.jet.from
		var tip: Vector3 = c.jet.to
		var side := from.direction_to(tip).cross(UP).normalized()
		for i in 72:
			var u := fposmod(t * 1.58 + i / 72.0, 1.0)
			var p := from.lerp(tip, u) + side * 0.091 * sin(u * 19.1 + t * 7.2)
			out.append(VoxelShape.cube(p, 0.087, rim if i % 4 else GEM, 1.34))
