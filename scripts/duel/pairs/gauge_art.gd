extends RefCounted
## An open rose caliper marks a changed thing. Bronze flight feathers
## mark a spreading front. Only the requested room invokes this painter.
const V := preload("res://scripts/duel/pairs/wing_etch.gd")
const ROSE := Color("fc668d")
const MINT := Color("7fecc7")
const GOLD := Color("ffb04b")
const ICE := Color("53dcff")
const UP := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK


static func palette(school: String) -> Array:
	match school:
		"size": return [Color("276d72"), MINT, Color("e7fffb"), GOLD]
		"ice": return [Color("304aa8"), ICE, Color("d7ffff"), Color("fe96b7")]
		"telekinesis": return [Color("341c60"), Color("aa76fb"), GOLD, Color("ffeeae")]
	return [Color("396a87"), Color("b6f5f7"), Color("ffefed"), ROSE]


static func pay(school: String) -> Dictionary:
	var ink := palette(school)
	return {"kind":"plaster", "colors":ink, "cold":[ink[0],ink[3]], "size":0.055, "fill":0.138,
		"emit":0.81, "climb_s":0.14, "burn_s":0.29, "linger_s":0.51, "top":0.78}


static func clamps(out: Array, a: Vector3, r: float, ink: Color) -> void:
	for v: Vector3 in [X, -X, Z, -Z]:
		var jaw := a + v * r
		V.line(out, jaw - UP * r * 0.38, jaw + UP * r * 0.38, 0.052, ink)
		for s: float in [-1.0,1.0]:
			var here := jaw + UP * r * 0.38 * s
			V.line(out, here, here - v * r * 0.4, 0.046, ink, 1.1)


static func feather(out: Array, a: Vector3, d: Vector3, w: float, n: int, broad: bool, still: bool) -> void:
	var side := d.cross(UP).normalized()
	if side.is_zero_approx():
		side = X
	var up := side.cross(d)
	var ink := MINT if broad else Color("deffff")
	var edge := GOLD if broad else ROSE
	for i in [-1.0, 1.0]:
		var base := a + up * sin(n * 2.57) * 0.25
		var tip: Vector3 = base + side * i * w
		var tail := tip - d * (0.43 if still else 0.68)
		V.line(out, tail, tip, 0.047, ink, 0.75)
		V.line(out, tip, tip.lerp(base, 0.39) - d * 0.16, 0.059, edge, 1.16)
		if broad:
			V.line(out, tip, tip - up * 0.33 - d * 0.18, 0.046, GOLD)
		else:
			out.append(VoxelShape.cube(tail - d * 0.13, 0.069, edge, 0.93))


# The four Size walls share a ground footprint, but signal different
# decisions before they arm. Only the slab renderer draws solid cover.
static func _wake(out: Array, a: Vector3, x: Vector3, z: Vector3, t: float, live: bool, reverse: bool) -> void:
	var beat := sin(4.4 * t + a.dot(x) * 1.23)
	var h := 0.77 + 0.086 * beat if live else 0.69 + 0.036 * beat
	var r := (0.17 if reverse else 0.264) if live else 0.214
	var centre := a + UP * h
	var side := x.rotated(z, 0.19 * beat)
	var high := UP.rotated(z, 0.19 * beat)
	# An open, tumbling timber frame hangs over a rising slipstream.
	for s: float in [-1.0, 1.0]:
		var lip := centre + side * r * s
		var seam := centre + high * r * s
		V.line(out, lip - high * r, lip + high * r, 0.071, V.BLUE)
		V.line(out, seam - side * r, seam + side * r, 0.078, GOLD)
		for j: float in [-1.0, 1.0]:
			out.append(VoxelShape.cube(lip + high * r * j, 0.102, ROSE, 0.86))
		for j in 11:
			var u := float(j) * 0.1
			var wake := a + UP * (0.047 + (h - r) * u)
			var angle := 3.3 * u - t * 3.9
			var drift := (x * cos(angle) + z * sin(angle)) * (0.093 + 0.127 * u) * s
			out.append(VoxelShape.cube(wake + drift, 0.065 + 0.023 * u, V.WHITE if live else ROSE, 0.83))
	V.line(out, centre - (side + high) * r, centre + (side + high) * r, 0.058, V.WHITE)


static func _billow(out: Array, a: Vector3, x: Vector3, z: Vector3, t: float, r: float, live: bool) -> void:
	var spread := clampf(r * 0.73, 0.37, 1.0)
	var loft := 0.77 + 0.23 * spread
	var wave := t * 4.16 - a.dot(x) * 1.64
	# Three separated, curling bands show the front's actual span. The
	# stepped tips run away from the caster, leaving the centre readable.
	for row in 3:
		for j in 13:
			var u := float(j) / 12.0
			var rise := 0.93 + row * 0.28 + 0.16 * sin(wave - u * 1.83) + u * u * 0.19
			var depth := 0.16 * sin(PI * u) + 0.12 * row
			var at := a + x * (u - 0.5) * 1.052 * spread + UP * rise * loft + z * depth * spread
			var light := j == 12 or (live and j == 10)
			var tint := GOLD if light else (V.WHITE if row == 2 else MINT)
			out.append(VoxelShape.cube(at, 0.061 + 0.043 * u, tint, 1.14 if light else 0.66))
			if j > 8:
				out.append(VoxelShape.cube(at - UP * 0.084 - z * 0.084, 0.071, V.BLUE, 0.39))
	for s: float in [-1.0, 1.0]:
		var root := a + UP * 0.067 + x * 0.382 * spread * s
		V.line(out, root - z * 0.26, root + z * 0.26, 0.087, MINT)
		V.line(out, root + z * 0.26, root + z * 0.06 - x * 0.16 * s, 0.075, GOLD, 0.98)
		for j in 5:
			var u := fposmod(0.21 * j + t * 0.68, 1.0)
			var spray := root + UP * u * loft * 0.76 + z * u * spread * 0.38
			out.append(VoxelShape.cube(spray, 0.049 + u * 0.036, MINT, 0.67))


static func _runners(out: Array, a: Vector3, x: Vector3, z: Vector3, t: float, live: bool, high: float) -> void:
	# Empty rails remain on the floor after a slab breaks or skates away.
	for s: float in [-1.0, 1.0]:
		var rail := a + x * s * 0.336 + UP * 0.049
		V.line(out, rail - z * 0.51, rail + z * 0.49, 0.087, ICE)
		V.line(out, rail + z * 0.49, rail + z * 0.31 - x * s * 0.112, 0.076, V.WHITE)
	if live:
		return
	# A split ice crown rises along the future cover. Its centre stays open.
	for i in range(-1, 2):
		var root := a + x * i * 0.257 + UP * 0.092
		var peak := root + UP * (high * (0.88 - 0.34 * absf(i))) + x * i * 0.084
		for s: float in [-1.0, 1.0]:
			var start := root + x * s * 0.106
			for j in 15:
				var u := float(j) / 14.0
				var glint := absf(u - fposmod(t * 1.12 + i * 0.16, 1.0)) < 0.085
				var tint := V.WHITE if glint else (ICE if s > 0.0 else V.BLUE)
				out.append(VoxelShape.cube(start.lerp(peak, u), 0.114 - 0.045 * u, tint, 1.24 if glint else 0.48))


static func _press(out: Array, a: Vector3, x: Vector3, z: Vector3, t: float, live: bool) -> void:
	var gap := 0.395 + sin(4.87 * t) * 0.044
	for s: float in [-1.0, 1.0]:
		var foot := a + x * s * gap + UP * 0.069
		var tip := foot + UP * (0.111 if live else 0.411)
		V.line(out, foot, tip, 0.111, GOLD)
		for here: Vector3 in [foot, tip]:
			V.line(out, here, here - x * s * 0.178, 0.095, V.WHITE)
		if live:
			continue
		# A pair of compact jaws enclose the short block. The raised
		# expansion glyph only appears on the actual stone.
		for j in 3:
			var tooth := foot + UP * (0.124 + j * 0.086)
			out.append(VoxelShape.cube(tooth - x * s * 0.044, 0.092, ROSE, 1.13))
		for j in 2:
			var cap := a + UP * (0.102 + j * 0.206) + x * s * 0.099
			out.append(VoxelShape.cube(cap, 0.196, Color("683b96"), 0.41))
			for face: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(cap + z * 0.104 * face, 0.073, GOLD, 0.98))


# Slabs use the Breakable's world-aligned box. Ink is attached to
# the current faces, following a sliding puck or a growing brick.
static func slab_faces(out: Array, panel: Dictionary, quiet: bool, age: float) -> void:
	var size: Vector3 = panel.size
	var r := size.x * 0.5
	var h := size.y
	var mid: Vector3 = panel.at + UP * (h * 0.5)
	var cold: bool = panel.cold
	var k := 0.5 if quiet else 0.5 + 0.5 * sin(age * 4.4)
	for face: Vector3 in [X, Z, -X, -Z]:
		var cheek := mid + face * (r + 0.014)
		var right := face.cross(UP)
		if cold:
			# The split leads down to the low runner. It disappears with
			# the tall slab, leaving the real direction of travel visible.
			if not panel.second:
				for j in 12:
					var u := float(j) / 11.0
					var stroke := cheek + UP * h * (0.42 - u * 0.84)
					stroke += right * (0.07 * sin(u * 9.6) + 0.22 * (0.4 - u))
					out.append(VoxelShape.cube(stroke, 0.105, V.BLUE, 0.17))
					if j % 3 == 0:
						out.append(VoxelShape.cube(stroke + right * 0.082, 0.067, V.WHITE, 0.65 + k * 0.68))
			else:
				V.line(out, cheek - right * r, cheek + right * r, 0.085, V.WHITE, 0.91)
		else:
			var tint := MINT if panel.second else GOLD
			var tip := cheek + UP * (h * (0.23 + 0.06 * k))
			for d: float in [-1.0, 1.0]:
				V.line(out, tip, tip - UP * r * 0.57 + right * r * 0.58 * d, 0.084, tint, 1.08)
			V.line(out, tip, cheek - UP * h * 0.24, 0.085, tint, 0.87)
			out.append(VoxelShape.cube(tip, 0.105, V.WHITE, 1.07))
		if out.size() > 706:
			return
	if cold and panel.second and not panel.way.is_zero_approx():
		var path: Vector3 = panel.way
		var lip := mid + UP * h * 0.51 + path * r * 0.71
		for d: float in [-1.0, 1.0]:
			V.line(out, lip, lip - path * 0.26 + path.cross(UP) * d * 0.17, 0.071, V.BLUE)


static func _wall(c: Node, out: Array, q: Dictionary, warning: bool) -> bool:
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP).normalized()
	var t := 0.37 if c.quiet else float(c.age)
	match c.spec.subject + "+" + c.spec.payload:
		"air+size":
			_wake(out, q.at, x, z, t, not warning, c.reverse)
		"size+air":
			_billow(out, q.at, x, z, t, float(q.r), not warning)
		"ice+size":
			_runners(out, q.at, x, z, t, not warning, float(c.cfg.slab_m))
		"telekinesis+size":
			_press(out, q.at, x, z, t, not warning)
		_:
			return false
	# Tiny ground teeth mark the real damage reach beyond each panel.
	for axis: Vector3 in [x, -x, z, -z]:
		for j in 3:
			var tip: Vector3 = q.at + axis * (float(q.r) - 0.074 * j) + UP * (0.091 - 0.021 * j)
			out.append(VoxelShape.cube(tip, 0.092 - 0.013 * j, GOLD if warning else V.WHITE, 0.87))
	return true


static func _base(c: Node, out: Array, q: Dictionary, ink: Array, warning: bool) -> void:
	if c.spec.form == "wall" and _wall(c, out, q, warning):
		return
	var hot: Color = ink[3] if warning else ink[1]
	var a: Vector3 = q.at + UP * 0.06
	var r := float(q.r)
	var school: String = c.spec.subject
	var turn: float = 0.0 if c.quiet else c.age * 2.09
	var wind := school in ["air","size"]
	var count := 4 if c.spec.form == "wall" else 7
	for i in count:
		var ray := X.rotated(UP, TAU * i / count + (turn * 0.54 if wind and not warning else 0.0))
		var cross := ray.cross(UP)
		var foot := a + ray * r * (0.78 if i % 2 else 0.49)
		if warning:
			V.line(out, foot + cross * 0.18, foot + ray * 0.22, 0.063, hot, 1.06)
			V.line(out, foot - cross * 0.18, foot + ray * 0.22, 0.063, hot, 1.06)
			continue
		var h := (0.73 + (i % 3) * 0.22) * (float(q.get("measure",1.0)) if school == "size" else 1.0)
		if wind:
			var crown := foot + UP * h + cross * 0.37
			V.line(out, foot, crown, 0.077, hot, 0.53)
			V.line(out, crown - ray * 0.21, crown + cross * 0.25, 0.072, ink[3], 1.16)
		elif school == "ice":
			V.shard(out, foot, UP * 0.58 + ray * 0.31, cross, 0.5)
		else:
			var block := foot + UP * (0.18 + sin(turn + i) * 0.14)
			out.append(VoxelShape.cube(block, 0.17, ink[0], 0.53))
			V.line(out, block + UP * 0.12, block + UP * 0.24 + ray * 0.09, 0.065, ink[2], 1.0)


static func paint(c: Node, out: Array) -> void:
	var ink := palette(c.spec.subject)
	var t: float = 0.0 if c.quiet else c.age
	for q: Dictionary in c.marks:
		_base(c, out, q, ink, true)
	if not c.trap.is_empty():
		_base(c, out, c.trap, ink, true)
	for q: Dictionary in c.fields:
		if out.size() < 670:
			_base(c, out, q, ink, false)
	for q: Dictionary in c.pops:
		var u := clampf((float(c.age) - float(q.born)) / 0.48, 0.0, 1.0)
		if out.size() < 750:
			clamps(out, q.at, float(q.k) * (0.22 + 0.17 * (1.0 - u)), ink[3].lerp(ink[0], u))
	if c.coat > 0.0 and is_instance_valid(c.source):
		clamps(out, c.source.torso.global_position, 0.43 * c.mantle_k, ink[1])
	if not c.jet.is_empty():
		var j: Dictionary = c.jet
		for i in 17:
			var u := (i + fmod(t * 8.41, 1.0)) / 17.0
			var at: Vector3 = j.from.lerp(j.to, u)
			var dist: float = at.distance_to(j.from)
			var x: Vector3 = j.dir.cross(UP).normalized()
			var r := 0.12
			if c.spec.subject in ["air","size"]:
				r = c.width(dist, 0.0, true)
			for s: float in [-1.0,1.0]:
				var tip := at + x * r * s
				V.line(out, tip, tip - j.dir * minf(0.49,dist), 0.052, ink[1 if i % 3 else 3], 0.98)
