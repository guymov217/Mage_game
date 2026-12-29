extends RefCounted
## Forged iron, brass bindings, and gold filings sweeping into the pole shoes.
## All centres come from the live cast. Loose fittings use their own swept voxel hulls.
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const IRON := Color("20263d")
const BLUE := Color("445978")
const EDGE := Color("abcbde")
const BRASS := Color("ce7026")
const AMBER := Color("ffb62a")
const HOT := Color("ffed99")
const COLD := Color("68caff")


static func release(_subject := "size", _payload := "metal") -> Dictionary:
	return {"chunks":[IRON, BLUE, BRASS, EDGE], "sparks":[AMBER, HOT], "light":AMBER, "n":14}


static func pay() -> Dictionary:
	return {"kind":"plaster", "colors":[IRON, BLUE, BRASS, AMBER], "cold":[BLUE, EDGE],
		"emit":0.64, "fill":0.13, "size":0.052, "climb_s":0.14, "burn_s":0.26, "linger_s":0.5, "top":0.73}


static func _steel(out: Array, at: Vector3, w: float, ink: Color) -> void:
	out.append(VoxelShape.cube(at, w, ink, 0.27 if ink != EDGE else 0.57, 0.94, 0.72))


static func _glint(out: Array, at: Vector3, w: float, ink: Color) -> void:
	out.append(VoxelShape.cube(at, w, ink, 1.06, 0.0))


# Carrier space, nose towards -Z. A riveted ball rolls inside two broken
# bands. Only filings and graduated marks extend beyond its contact radius.
static func flight(k: float, t: float, scrambled := false) -> Array:
	var out := []
	var r := k * float(Tuning.value("lab.wrench").radius_m)
	var roll := Basis(Vector3(0.87, 0.48, 0.12).normalized(), t * 4.3)
	for y in range(-2, 3):
		for x in range(-2, 3):
			for z in range(-2, 3):
				var d := x*x + y*y + z*z
				if d < 3 or d > 6:
					continue
				var p := roll * Vector3(x, y, z) * (r * 0.36)
				var ink := BLUE if p.y > 0 else IRON
				if z == 0:
					ink = BRASS if not scrambled else BLUE
				elif absi(z) == 2 and x == 0:
					ink = EDGE
				_steel(out, p, r * 0.405, ink)
	for side: int in [-1, 1]:
		for i in 14:
			var a := (i - 6.5) * 0.166 + t * 1.75
			var axis := (X * cos(a) + UP * sin(a)) * side
			if scrambled and i % 3:
				continue
			_glint(out, (axis * 1.19 + Z * side * 0.24) * r, r * 0.21, COLD if scrambled else AMBER)
			if i % 4 == 1:
				_glint(out, axis * r * 1.46, r * 0.18, EDGE if scrambled else HOT)
		if not scrambled:
			for j in 9:
				var u := fposmod(j / 9.0 - t * 2.8, 1.0)
				var a := side * 0.63 + u * 1.14
				var p := (X * cos(a) + UP * sin(a)) * side * (1.0 - u * 0.78) + Z * (0.68 + 2.8 * u)
				_glint(out, p * r, r * (0.22 - 0.17 * u), AMBER)
	return out


# A working horseshoe magnet. The broad feet and two inward stepped pole
# shoes leave a clear notch down the middle, even in the distant silhouette.
static func _magnet(out: Array, at: Vector3, x: Vector3, y: Vector3, w: float, h: float,
		t: float, live: bool, off: bool) -> void:
	var z := x.cross(y)
	var unit := w * 0.41
	var hue := COLD if off else (HOT if live else AMBER)
	var rows := clampi(ceili(h / unit), 3, 15)
	for i in range(-2, 3):
		_steel(out, at + x * (i * w * 0.38), unit, BLUE if i else BRASS)
	for side: int in [-1, 1]:
		var corner := at + x * (side * w)
		var top := corner + y * h
		for i in rows:
			var a := corner.lerp(top, float(i) / rows)
			_steel(out, a, unit, BRASS if i == 1 else IRON)
			if i % 2 == 0:
				for face: int in [-1, 1]:
					_steel(out, a + z * (unit * 0.56 * face), unit * 0.39, EDGE)
		for i in 3:
			var tooth := top - x * (side * i * w * 0.27)
			_steel(out, tooth, unit * 1.16, BLUE if i < 2 else EDGE)
			_glint(out, tooth + y * (unit * 0.61), unit * 0.36, hue)
		if off:
			continue
		for j in 8:
			var u := fposmod(j * 0.125 + t * 0.68, 1.0)
			var pull := top - x * (side * w * (0.58 + 0.39 * (1.0 - u)))
			pull += y * w * 0.82 * sin(PI * u) + z * w * side * 0.39 * (1.0 - u)
			_glint(out, pull, w * (0.062 + 0.072 * u), hue)


static func _wall(out: Array, q: Dictionary, x: Vector3, z: Vector3, t: float, off: bool) -> void:
	var live := q.has("peak")
	var k := float(q.get("measure", 0.65))
	var half := minf(0.41, float(q.r) * 0.36)
	var at: Vector3 = q.at + UP * 0.11
	var high := 0.59 + 0.44 * k if live else 0.46
	_magnet(out, at, x, UP, half, high, t, live, off)
	for side: int in [-1, 1]:
		var lip := at + z * (side * float(q.r))
		for i in range(-1, 2):
			_glint(out, lip + x * i * 0.083 - z * (side * absi(i) * 0.077), 0.067, COLD if off else AMBER)


static func _post(out: Array, q: Dictionary, x: Vector3, z: Vector3, t: float, off: bool) -> void:
	var h := 0.47 + 0.62 * float(q.get("measure", 0.0))
	var at: Vector3 = q.at
	for i in 11:
		var neck := at + UP * ((i + 0.5) * h / 11.0)
		_steel(out, neck, 0.31 if i in [0, 1, 9] else 0.22, BLUE if i % 3 else BRASS)
		for side: int in [-1, 1]:
			var axis := x.rotated(UP, i * 0.68 + t * 0.91) * side
			_glint(out, neck + axis * 0.174, 0.055, COLD if off else AMBER)
	for d: Vector3 in [x, -x, z, -z]:
		for j in 5:
			_steel(out, at + d * (0.16 + j * 0.122) + UP * (0.52 - j * 0.104), 0.15, BLUE if j else EDGE)
	_magnet(out, at + UP * h, x, UP, 0.44, 0.49, t, q.has("peak"), off)


# A horizontal lock plate inside a chamfered diamond, with toothed keyways.
static func _rune(out: Array, q: Dictionary, t: float, off: bool, arm: float) -> void:
	var at: Vector3 = q.at + UP * 0.058
	var r := float(q.r)
	var live := q.has("peak")
	var hue := COLD if off else AMBER
	for i in 4:
		var d := X.rotated(UP, PI * 0.5 * i)
		var side := d.cross(UP)
		for j in 16:
			var u := j / 16.0
			var v := d.lerp(side, u)
			_steel(out, at + v * (r * 0.89), r * 0.083, BRASS if j % 4 == 0 else BLUE)
			_glint(out, at + v * (r * 0.79) + UP * 0.026, r * 0.047, hue)
			if j % 3 == 1:
				_glint(out, at + v * (r * 0.68) + UP * 0.028, r * 0.039, hue)
		for j in range(-1, 2):
			_steel(out, at + d * (r * 0.93) + side * (j * r * 0.083), r * 0.097, EDGE)
	var lift := 0.23 if live else 0.02 + 0.012 * sin(2.4 * t) + 0.09 * sin(PI * arm)
	_magnet(out, at - Z * (r * 0.24) + UP * lift, X, Z, r * 0.21, r * 0.46, t, live, off)


static func _stream(c: Node, out: Array, t: float) -> void:
	var j: Dictionary = c.jet
	var side: Vector3 = j.dir.cross(UP).normalized()
	if side.is_zero_approx():
		side = X
	var n := clampi(ceili(j.from.distance_to(j.to) * 8.0), 3, 128)
	for i in n:
		var u := (i + 0.5) / n
		var at: Vector3 = j.from.lerp(j.to, u)
		var k: float = c.at_range(at.distance_to(j.from))
		var axis := side.rotated(j.dir, i * 0.41 + u - t * 2.9)
		_steel(out, at, 0.098 * k, EDGE if i % 6 == 1 else BLUE)
		for s: int in [-1, 1]:
			_glint(out, at + axis * s * 0.092 * k, 0.038 * k, COLD if c.scrambled else AMBER)


static func _tug(out: Array, q: Dictionary, t: float) -> void:
	if not is_instance_valid(q.part) or q.part.severed or q.part.missing or not q.part.is_inside_tree():
		return
	var a: Vector3 = q.part.to_global(q.tile.lp)
	var b: Vector3 = q.at
	var side := a.direction_to(b).cross(UP).normalized()
	_steel(out, b, 0.135 * float(q.k), BLUE)
	if side.is_zero_approx():
		side = X
	for s: int in [-1, 1]:
		for i in 12:
			var u := fposmod(i / 12.0 + t * 2.0, 1.0)
			var arc := a.lerp(b, u) + side * s * (0.092 + 0.092 * sin(u * PI))
			_glint(out, arc, 0.036, HOT if i % 4 == 1 else AMBER)
		_glint(out, a + side * s * 0.061, 0.043, HOT)
		_glint(out, b + side * s * 0.077 * float(q.k), 0.047 * float(q.k), AMBER)


static func show(c: Node, out: Array) -> void:
	var t: float = 0.0 if c.quiet else c.age
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP)
	var off: bool = c.scrambled
	if not c.jet.is_empty():
		_stream(c, out, t)
	if not off:
		for q: Dictionary in c.tugs:
			_tug(out, q, t)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var plate := 0.053 + 0.023 * float(c.mantle_k)
		for i in 6:
			var axis := X.rotated(UP, i * TAU / 6.0 + t * 0.39)
			var side := axis.cross(UP)
			var base: Vector3 = c.source.torso.global_position + axis * (0.27 + plate)
			for j in range(-1, 2):
				for step in 4:
					var p := base + (side * j + UP * (step - 1.5)) * plate
					_steel(out, p, plate * 1.04, BLUE if step < 3 else EDGE)
					if j == 0:
						_glint(out, p + axis * (plate * 0.77), plate * 0.52, COLD if off else AMBER)
	for q: Dictionary in c.marks + c.fields + ([] if c.trap.is_empty() else [c.trap]):
		match c.spec.form:
			"wall": _wall(out, q, x, z, t, off)
			"raise": _post(out, q, x, z, t, off)
			"rune":
				var arm := 1.0 if c.quiet else clampf(float(c.age) / float(c.cfg.arm_s), 0.0, 1.0)
				_rune(out, q, t, off, arm)
			"nova":
				var d: Vector3 = c.ev.tip.direction_to(q.at).slide(UP).normalized()
				var k := float(q.get("measure", 0.5))
				if not d.is_zero_approx():
					_magnet(out, q.at + UP * 0.108, d.cross(UP), UP, 0.31, 0.22 + 0.24 * k, t, q.has("peak"), off)
	for q: Dictionary in c.pops:
		var u := clampf((float(c.age) - float(q.born)) / 0.48, 0.0, 1.0)
		if u >= 1.0:
			continue
		for i in 12:
			var d := x.rotated(UP, i * 2.4)
			var hop := 0.11 if c.quiet else (0.24 + (i % 3) * 0.097) * sin(PI * u)
			var p: Vector3 = q.at + d * float(q.k) * (0.12 if c.quiet else u * 0.36) + UP * hop
			_glint(out, p, (1.0 - u) * 0.061, COLD if off else (HOT if i % 3 else AMBER))


static func glows(c: Node) -> Array:
	var lights := []
	for q: Dictionary in c.pops + c.fields + c.marks:
		lights.append({"at":q.at + UP * 0.35, "e":0.68, "r":1.73, "c":COLD if c.scrambled else AMBER})
		if lights.size() == 3:
			break
	return lights
