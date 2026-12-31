extends RefCounted
## A fork of smoke carries a copper arrow. The same arrow rides the edge
## of a print of the struck pose, then climbs (or descends) the living coat.
const UP := Vector3.UP
const INK := Color("100d20")
const INDIGO := Color("3b3058")
const MIST := Color("9d92c4")
const COPPER := Color("ff852d")
const IVORY := Color("ffe2a6")


static func _cell(out: Array, at: Vector3, w: float, tint: Color, emit := 0.0) -> void:
	if w > 0.005 and out.size() < 920:
		out.append(VoxelShape.cube(at, w, tint, emit, 0.88, 0.24))


static func _arrow(out: Array, at: Vector3, x: Vector3, d: Vector3, k: float, emit := 0.62) -> void:
	for i in range(-4, 5):
		var p := at + (x * i * 0.052 - d * absi(i) * 0.042) * k
		_cell(out, p, k * 0.072, IVORY if i == 0 else COPPER, emit)


static func flight(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var split := bool(look.bright)
	var time := t * (0.2 if look.get("quiet", false) else 1.0)
	for s: int in [-1, 1]:
		for i in 17:
			var u := i / 16.0
			var wave := u * 6.6 - time * 7.2
			var x := s * (0.04 + u * 0.24 + sin(wave) * u * 0.096)
			var p := Vector3(x, u * (0.12 + s * 0.14 * cos(wave)), minf(speed * t, 1.16) * u)
			_cell(out, p, 0.164 - u * 0.115, IVORY if split else INK)
			if split or look.haze:
				_cell(out, p + Vector3(s * 0.087, 0.065 * cos(wave), 0), 0.072 - u * 0.044, MIST if i % 4 else INDIGO)
	_arrow(out, Vector3(0, 0.14, -0.11), Vector3.RIGHT, UP, 1.0, 0.0)
	return out


# Capture separate lateral intervals for each limb. Normalise their heights
# once; a delayed receipt must never draw the pose after knockback.
static func snapshot(f: Fighter, sh: Dictionary) -> void:
	var axis: Vector3 = sh.dir
	if axis.is_zero_approx():
		axis = Vector3.FORWARD
	var x := axis.cross(UP)
	var profile := []
	var depths := []
	var top := 0.01
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var delta: Vector3 = p.global_position - sh.foot
		var inv := p.global_basis.transposed()
		var h := (inv * UP).abs().dot(p.half_ext)
		var w := (inv * x).abs().dot(p.half_ext)
		top = maxf(top, delta.y + h)
		profile.append(Vector4(delta.dot(x), delta.y, w, h))
		depths.append(Vector2(delta.dot(axis), (inv * axis).abs().dot(p.half_ext)))
	sh.profile = profile
	sh.depths = depths
	sh.top = top


static func _print(out: Array, q: Dictionary, elapsed: float, tell: float) -> void:
	var sh: Dictionary = q.sh
	if sh.is_empty():
		return
	if not sh.has("profile"):
		snapshot(q.f, sh)
	var d: Vector3 = sh.dir
	if d.is_zero_approx():
		d = Vector3.FORWARD
	var x := d.cross(UP)
	var grow := float(q.k) > 1.0
	var beat := smoothstep(0.0, tell * 0.75, elapsed)
	var fade := 1.0
	# It stands still a beat, and then runs back into his feet as he fills it.
	var home_ := 1.0 - smoothstep(tell + 0.05, tell + 0.45, elapsed)
	var spine: Vector3 = sh.tip - sh.foot
	var reach := spine * (lerpf(0.22, 1.0, beat) if grow else lerpf(1.6, 1.0, beat)) * maxf(home_, 0.04)
	var n := clampi(ceili(reach.length() / 0.075), 4, 62)
	var overhead := spine.length_squared() < 0.0001
	if overhead:
		n = 12
	var step := maxf(0.075, reach.length() / n * 1.09)
	for i in n:
		var u := (i + 0.5) / n
		var far := reach.length() * u
		var climb := float(sh.get("climb", INF))
		var mid: Vector3 = sh.foot + d * minf(far, climb) + UP * (0.03 - step * 0.35 + maxf(0.0, far - climb))
		if overhead:
			mid = sh.foot + d * (u - 0.5) * n * step + UP * 0.027
		var occupied := {}
		for index in sh.profile.size():
			var band: Vector4 = sh.profile[index]
			var v := absf(u * float(sh.top) - band.y) / maxf(0.03, band.w)
			if overhead:
				# Straight overhead the silhouette is a plan view.
				var depth: Vector2 = sh.depths[index]
				v = absf((u - 0.5) * n * step - depth.x) / maxf(0.03, depth.y)
			if v > 1.0:
				continue
			var w := band.z * sqrt(1.0 - v * v)
			for j in range(roundi((band.x - w) / step), roundi((band.x + w) / step) + 1):
				occupied[j] = true
		for j: int in occupied:
			var p := mid + x * step * j
			var rim := not occupied.has(j + 1) or not occupied.has(j - 1)
			_cell(out, p, step * fade, INDIGO if rim else INK)
	# At zenith the print is under the feet, so turn the marker upright.
	if reach.length() < 0.45:
		for s: int in [-1, 1]:
			_arrow(out, sh.foot + x * s * 0.47 + UP * (0.49 - beat * 0.34), x, -UP, fade * 0.82)
	else:
		var top_: float = maxf(0.0, reach.length() - float(sh.get("climb", INF)))
		_arrow(out, sh.foot + d * minf(reach.length(), float(sh.get("climb", INF))) + UP * (0.117 + top_), x, d if grow else -d, fade * 1.24)


static func _follow(out: Array, q: Dictionary, x: Vector3, time: float) -> void:
	if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
		return
	var torso: VoxelPart = q.f.torso
	var k := float(q.k)
	var axis := UP if k > 1.0 else -UP
	var span := maxf(0.49, torso.half_ext.x + 0.29) * k
	for s: int in [-1, 1]:
		var a := torso.global_position + x * span * s
		_arrow(out, a + axis * (0.27 + sin(time * 3.8) * 0.063), x, axis, 0.79)
		for i in 6:
			var p := a - axis * (i - 1) * 0.085
			_cell(out, p, 0.093, INDIGO if i % 2 else INK)
			_cell(out, p + x * s * 0.072, 0.039 if i % 3 else 0.068, COPPER, 0.38)


static func _gate(out: Array, a: Vector3, x: Vector3, time: float, phase: float) -> void:
	for i in 13:
		var u := i / 12.0
		var sweep := sin(phase + u * 6.7 - time * 3.1)
		var p := a + UP * (0.093 + u * (1.68 + 0.21 * sin(phase))) + x * sweep * u * 0.14
		_cell(out, p, 0.273 - u * 0.159, INK)
		_cell(out, p + x * 0.15 + UP * 0.053, 0.17 - u * 0.097, INDIGO if i != 6 else COPPER)
		if i == 11:
			_arrow(out, p + UP * 0.19, x, UP, 0.71)


static func _block(out: Array, c: Node, x: Vector3, d: Vector3) -> void:
	var h := float(c.cfg.block_m) * float(c.block_k)
	var unit := h / 9.0
	for i in 9:
		var a: Vector3 = c.post + UP * unit * (i + 0.5)
		for j in range(-2, 3):
			for b in range(-1, 2):
				var p := a + (x * j + d * b) * unit
				_cell(out, p, unit * 1.05, INDIGO if abs(j) == 2 or i == 8 else INK)
		for s: int in [-1, 1]:
			var lip := a + x * unit * 2.61 * s
			_cell(out, lip, unit * (0.61 if i % 3 == 0 else 0.34), IVORY if i == 8 else COPPER, 0.39)
	if not is_equal_approx(c.block_k, 1.0):
		for s: int in [-1, 1]:
			var axis := UP if c.block_k > 1.0 else -UP
			_arrow(out, c.post + UP * h * 0.62 + d * unit * s * 1.74, x, axis, unit * 6.4)
	# The smoke spilling from the corners ends at the dangerous extent.
	for axis: Vector3 in [x, -x, d, -d]:
		for i in 10:
			var u := (i + 1) / 10.0
			var p: Vector3 = c.post + axis * float(c.cfg.root_m) * float(c.block_k) * u
			_cell(out, p + UP * unit * (1.0 - u), unit * (1.35 - u * 0.67), INDIGO if i == 9 else INK)
			if i == 9:
				_cell(out, p + UP * unit * 0.44, unit * 0.38, COPPER, 0.54)


static func _rune(out: Array, a: Vector3, x: Vector3, d: Vector3, time: float, radius: float) -> void:
	# An hourglass cut through two opposed wedges. Sand crosses the neck.
	for s: int in [-1, 1]:
		for side: int in [-1, 1]:
			var corner := (x * side * 0.82 + d * s).normalized()
			for j in 5:
				var p := a + corner * lerpf(0.88, radius, (j + 1) / 5.0)
				_cell(out, p + UP * 0.047, 0.128, INDIGO if j < 4 else COPPER, 0.27)
		for i in 7:
			var p := a + d * s * i * 0.105 + UP * 0.039
			for j in range(-i, i + 1):
				var edge := absi(j) == i
				_cell(out, p + x * j * 0.086, 0.113, INDIGO if edge else INK)
				if edge or (i == 6 and j % 2 == 0):
					_cell(out, p + x * j * 0.086 + UP * 0.084, 0.072, COPPER if edge else MIST, 0.52)
	for j in 8:
		var u := fposmod(j * 0.125 + time * 0.55, 1.0)
		_cell(out, a + d * (u - 0.5) + UP * (0.14 + sin(u * PI) * 0.16), 0.063, IVORY, 0.68)


## The dial's black hand lies as his shadow would: past the rim it will make him big, short of it small; no light, no hand.
static func _hand(out: Array, a: Vector3, sh: Dictionary, radius: float) -> void:
	if sh.is_empty():
		return
	var d: Vector3 = sh.dir
	if d.is_zero_approx():
		d = Vector3.FORWARD
	var x := d.cross(UP)
	var grow: bool = sh.grow
	var long := radius * (1.35 if grow else 0.45)
	var n := ceili(long / 0.08)
	for i in n:
		var u := (i + 0.5) / n
		for j in range(-2, 3):
			if absf(j) <= 2.0 * (1.0 - u) + 0.3:
				_cell(out, a + d * long * u + x * j * 0.08 + UP * 0.07, 0.09, INK)
	_arrow(out, a + d * long + UP * 0.12, x, d if grow else -d, 0.95)


static func paint(c: Node, out: Array) -> void:
	var age := float(c.age)
	var time := age * (0.18 if c.quiet else 1.0)
	var d: Vector3 = c.flat_aim()
	var x := d.cross(UP)
	for q: Dictionary in c.dials:
		if is_instance_valid(q.f):
			_print(out, q, age - float(q.born), float(q.tell))
	for q: Dictionary in c.changes.values():
		_follow(out, q, x, time)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.104), 2, 164)
		for i in n:
			var u := i / float(n)
			var p := a.lerp(b, u)
			var wave := sin(time * 6.7 - i * 0.31)
			_cell(out, p, 0.127, INK)
			_cell(out, p + x * wave * 0.126 + UP * 0.081, 0.086, INDIGO if i % 5 else MIST)
			if i % 16 == 8:
				_arrow(out, p + UP * 0.11, x, c.jet.dir, 0.81)
	for puff: Dictionary in c.puffs:
		var u := clampf((age - float(puff.born)) / 0.45, 0.0, 1.0)
		for i in 17:
			var way := d.rotated(UP, i * 2.4)
			for j in 5:
				var drift := way * float(puff.r) * sqrt(u) * (0.96 - j * 0.089)
				var lift := UP * sin(u * PI) * (0.29 + 0.23 * cos(i) + j * 0.09)
				_cell(out, puff.at + drift + lift, (0.29 - j * 0.029) * (1.0 - u), INK if j < 3 else INDIGO)
	for i in c.teeth.size():
		_gate(out, c.teeth[i], x, time, i * 1.75)
		for s: int in [-1, 1]:
			var lip: Vector3 = c.teeth[i] + d * s * float(c.cfg.wall_m)
			_cell(out, lip + UP * 0.065, 0.153, INDIGO)
			_cell(out, lip + UP * 0.154, 0.068, COPPER, 0.44)
	if c.post.is_finite():
		_block(out, c, x, d)
	if not c.trap.is_empty():
		_rune(out, c.trap.at, x, d, time, float(c.trap.r))
		_hand(out, c.trap.at, c.hand, float(c.trap.r))
