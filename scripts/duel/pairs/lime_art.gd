extends RefCounted
## Block and three suspended amber threads for the hand. The inverse
## order builds an open comb of ochre, dark basalt and contrasting chips.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const VIOLET := Color("9b54ff")
const PLUM := Color("371947")
const PINK := Color("e8bfff")
const HONEY := Color("ffae24")
const RESIN := Color("b34717")
const BUBBLE := Color("fff09a")
const SOOT := Color("342e43")
const SLATE := Color("817a95")
const GOLD := [RESIN, HONEY, BUBBLE]
const HAND := [PLUM, VIOLET, PINK]


static func release(full: bool) -> Dictionary:
	return {"chunks":GOLD if full else HAND, "sparks":[PINK,HONEY], "light":HONEY if full else VIOLET, "n":14}


static func pay(full: bool) -> Dictionary:
	return {"kind":"plaster", "colors":GOLD if full else HAND, "cold":[RESIN, BUBBLE] if full else [PLUM, PINK],
		"emit":0.72, "fill":0.16, "size":0.054, "climb_s":0.124, "burn_s":0.32, "linger_s":0.64, "top":0.81}


static func _put(out: Array, at: Vector3, sz: float, tint: Color, glow := 0.0) -> void:
	if out.size() < 794:
		out.append(VoxelShape.cube(at, sz, tint, glow, 0.9, 0.71 if tint in GOLD else 0.14))


static func _strand(out: Array, a: Vector3, b: Vector3, n: int, w: float, sag: float, honey := true) -> void:
	for i in n:
		var s := (i + 0.5) / n
		var tint: Color = (BUBBLE if honey else PINK) if i == 1 else (HONEY if honey else VIOLET)
		var p := a.lerp(b, s) - UP * (sag * sin(PI * s))
		_put(out, p, w * (1.16 - 0.35 * sin(s * PI)), tint, 0.79)


static func _load(out: Array, at: Vector3, basis: Basis, item: Dictionary, s: float, tiny := false) -> void:
	var plank := String(item.kind) in ["wood", "paper", "crate", "straw"]
	var syrup := String(item.kind) == "resin"
	var x := basis.x * s
	var y := basis.y * s
	var z := basis.z * s
	if plank:
		_put(out, at, 0.94 * s, Color("663921"))
		var long := String(item.model).contains("bench")
		for i: float in [-1.0, 1.0]:
			if long:
				_put(out, at + x * 0.76 * i, s * 0.67, Color("995627"))
				_put(out, at + x * 0.72 * i - y * 0.57, s * 0.33, Color("563026"))
			for j: float in [-1.0, 1.0]:
				_put(out, at + x * 0.34 * i + y * 0.34 * j, s * 0.44, Color("c48446"))
				if not tiny:
					_put(out, at + x * 0.34 * i + y * 0.34 * j + z * 0.44, s * 0.19, BUBBLE, 0.25)
					_put(out, at + x * 0.34 * i + y * 0.34 * j - z * 0.44, s * 0.19, BUBBLE, 0.25)
		if not tiny:
			_strand(out, at + (x + y) * 0.42 + z * 0.52, at - (x + y) * 0.42 + z * 0.52, 6, 0.22 * s, 0.0)
		return
	_put(out, at, s * 0.89, RESIN if syrup else SOOT)
	_put(out, at + y * 0.185 + x * 0.136, s * 0.72, HONEY if syrup else SLATE, 0.13)
	_put(out, at - x * 0.244 - z * 0.32, s * 0.53, BUBBLE if syrup else Color("b4aac2"), 0.21)
	_put(out, at + y * 0.53 + z * 0.204, s * 0.24, BUBBLE, 0.98)
	if not tiny:
		for i: float in [-1.0, 1.0]:
			_strand(out, at + x * (i * 0.44) + y * 0.35 + z * 0.26, at + x * i * 0.56 - y * 0.49, 6, s * 0.16, 0.03)


static func flight(age: float, speed: float, obj: Dictionary, still: bool) -> Array:
	var out := []
	var curl := 0.72 if still else 0.68 + 0.12 * cos(age * 16.0)
	var s := clampf(0.248 + 0.039 * sqrt(float(obj.kg)), 0.27, 0.37)
	_load(out, Vector3.ZERO, Basis.IDENTITY, obj, s)
	Hand.far_cubes(out, Transform3D(Basis.IDENTITY, Vector3.BACK * 0.176 + UP * 0.186), s * 1.73, curl)
	for i in 3:
		var a := Vector3.RIGHT * (i - 1) * s * 0.45 - UP * 0.107
		var tail := clampf(speed * 0.052, 0.37, 0.91) * (1.0 if i == 1 else 0.67)
		_strand(out, a, a + Vector3.BACK * tail, 10, 0.064, 0.086 if still else 0.08 + sin(i + age * 12.0) * 0.038, i != 1)
	return out


static func _comb(out: Array, at: Vector3, x: Vector3, y: Vector3, r: float, full: bool) -> void:
	var n := 6 if full else 4
	for i in n:
		var a := TAU * float(i) / n
		var b := a + TAU / n
		var start := at + (x * cos(a) + y * sin(a)) * r
		var end := at + (x * cos(b) + y * sin(b)) * r
		_strand(out, start, end, 4, r * (0.26 if full else 0.34), 0.016, full or i % 2 == 1)
		_put(out, start, 0.36 * r, RESIN if full else PLUM, 0.32)


# The warning shows the same silhouette as the live panel, with an
# unlit core. Each panel stays centred on its own footprint.
static func _snare(out: Array, foot: Vector3, x: Vector3, z: Vector3, h: float, t: float, armed: bool) -> void:
	var swing := sin(t * 4.1 + foot.dot(x) * 0.94)
	var curl := 0.39 + 0.17 * swing if armed else 0.18
	var palm := foot + UP * (h * 0.54)
	for j in 6:
		var u := float(j) / 5.0
		_put(out, foot.lerp(palm, u) + UP * 0.07, 0.184 - 0.052 * u, VIOLET if j % 2 else PLUM, 0.25)
	for j in 3:
		for i in 3:
			_put(out, palm + x * (i - 1) * 0.111 + UP * (j - 1) * 0.109, 0.126, PLUM if i == 1 else VIOLET, 0.43)
	_put(out, palm + z * 0.064, 0.121, BUBBLE if armed else PINK, 1.1)
	_put(out, palm - z * 0.064, 0.121, BUBBLE if armed else PINK, 1.1)
	for i in 5:
		var thumb := i == 0
		var side := float(i) - 2.5
		var root := palm + x * (-0.15 if thumb else side * 0.086) + UP * (0.0 if thumb else 0.12)
		var rise := h * (0.12 if thumb else 0.354 - 0.054 * absf(side))
		var tip := root
		for j in 6:
			var u := float(j + 1) / 6.0
			var spread := (-0.228 if thumb else side * 0.109) * u
			tip = root + UP * rise * u + x * spread - z * (curl * u * u * 0.55)
			_put(out, tip, 0.106 - u * 0.032, PINK if j == 5 else VIOLET, 0.82)
		if i in [0, 4]:
			var drip := tip - UP * (0.26 + 0.07 * swing) + z * 0.042
			_strand(out, tip, drip, 5, 0.058, 0.0)
			_put(out, drip, 0.104, HONEY, 1.16)


static func _hive(out: Array, foot: Vector3, x: Vector3, z: Vector3, h: float, t: float, armed: bool) -> void:
	var beat := sin(t * 3.4 + foot.dot(x) * 1.43)
	for j in 9:
		var base := foot + x * (j - 4) * 0.116
		var size := 0.145 + 0.044 * float((j * 7) % 3)
		_put(out, base + UP * 0.083, size, SOOT if j % 2 else SLATE, 0.05)
		if j % 2 == 0:
			_put(out, base + UP * 0.176, 0.112, RESIN, 0.42)
	for j in (3 if armed else 1):
		var r := 0.252 if armed else h * 0.43
		var side := (-0.119 if j == 1 else 0.067) if armed else 0.0
		var mid := foot + UP * (0.356 + 0.478 * j if armed else h * 0.60) + x * side
		_comb(out, mid, x, UP, r, true)
		var tip := mid + UP * (r * 0.84) + z * 0.036
		var drop := tip - UP * r * (0.53 + 0.15 * beat)
		_strand(out, tip, drop, 3, 0.048, 0.0)
		_put(out, drop, 0.079, BUBBLE, 1.27 if armed else 0.66)
	for side: float in [-1.0, 1.0]:
		var a := foot + x * 0.434 * side + UP * 0.182
		var b := foot + x * 0.234 * side + UP * 0.364
		_strand(out, a, b, 4, 0.107, 0.012)
		_put(out, a + UP * 0.092, 0.118, HONEY, 0.9)


static func _wall(c: Node, out: Array, q: Dictionary, x: Vector3, z: Vector3, t: float, armed: bool) -> void:
	var rise := 0.62 if c.quiet else clampf((c.age - q.born) / maxf(0.01, float(q.due) - float(q.born)), 0.0, 1.0)
	var h: float = c.height(q)
	if c.full:
		_hive(out, q.at, x, z, h if armed else h * (0.29 + 0.119 * rise), t, armed)
	else:
		_snare(out, q.at, x, z, h if armed else h * (0.69 + 0.16 * rise), t, armed)


static func paint(c: Node, out: Array) -> void:
	var z: Vector3 = c.flat_aim()
	var x := z.cross(UP).normalized()
	var t: float = 0.14 if c.quiet else c.age
	for h: Dictionary in c.bonds.values():
		if not c.valid_bond(h):
			continue
		var p: VoxelPart = h.p
		var at: Vector3 = c.centre(h)
		var basis := p.global_basis.orthonormalized()
		var ref: Vector3 = basis * h.axis
		var across := ref.cross(UP if absf(ref.y) < 0.94 else z).normalized()
		var above := across.cross(ref).normalized()
		_comb(out, at, across, above, 0.164 if c.full else 0.128, c.full)
		for i in 3:
			var start := at + across * (i - 1) * 0.112 + ref * 0.066
			var drop := 0.16 + 0.084 * (1.0 + sin(5.1 * t + i * 1.7))
			_strand(out, start, start - UP * drop, 5, 0.054, 0.0)
			_put(out, start - UP * drop, 0.069, BUBBLE, 1.06)
		if c.full and not h.cell.is_empty():
			_strand(out, p.to_global(h.mid - h.ends), p.to_global(h.mid + h.ends), 8, 0.065, 0.04)
		for i in h.stock.size():
			var pos: Vector3 = c.cargo_at(h, h.stock[i])
			var big: bool = not c.full and i == 0
			_load(out, pos, basis, h.stock[i], 0.33 if big else 0.18, not big)
			_strand(out, at, pos, 5, 0.066, 0.085)
	if not c.jet.is_empty():
		var steps := clampi(ceili(c.jet.from.distance_to(c.jet.to) * 4.7), 5, 65)
		for i in steps:
			var f := (i + fposmod(t * 6.3, 1.0)) / steps
			var at: Vector3 = c.jet.from.lerp(c.jet.to, f)
			_put(out, at, 0.096 if i % 5 == 0 else 0.059, HONEY if c.full else VIOLET, 0.91)
			_put(out, at + x * 0.09 * cos(f * 17.0) - UP * 0.092, 0.046, BUBBLE, 0.82)
	for g: Dictionary in c.trips:
		var at: Vector3 = g.at.lerp(g.to, 0.32 if c.quiet else clampf((c.age - g.born) * 4.0, 0.0, 1.0))
		if out.size() < 610:
			Hand.far_cubes(out, Hand.facing(at + UP * 0.17, g.at.direction_to(g.to) if g.at != g.to else z), 0.41, 0.63)
	for q: Dictionary in c.fields:
		var top: Vector3 = q.at + UP * c.height(q)
		if c.spec.form == "wall":
			_wall(c, out, q, x, z, t, true)
		elif c.height(q) > 0.52:
			_comb(out, q.at.lerp(top, 0.55), x, UP, minf(c.height(q) * 0.37, 0.51), c.full)
			if not c.full and out.size() < 510:
				Hand.far_cubes(out, Hand.facing(top, z), 0.51, 0.38 + sin(4.3 * t) * 0.12)
			elif c.full:
				_comb(out, q.at.lerp(top, 0.86) + x * 0.18, x, UP, 0.184, true)
			for i in 3:
				var sag := 0.11 * sin(t * 4.3 + i)
				_strand(out, q.at + x * (i - 1) * 0.37, top + x * (i - 1) * (0.28 + sag), 10, 0.114, 0.14, c.full or i != 1)
			_put(out, top, 0.193, BUBBLE, 1.37)
		else:
			_comb(out, q.at + UP * 0.061, x, z, float(q.r) * 0.64, c.full)
		for item: Dictionary in q.stock:
			_load(out, q.at + item.offset, Basis.IDENTITY, item, 0.225, true)
	for q: Dictionary in c.marks + ([] if c.trap.is_empty() else [c.trap]):
		if c.spec.form == "wall":
			_wall(c, out, q, x, z, t, false)
			continue
		_comb(out, q.at + UP * 0.068, x, z, float(q.r) * 0.6, c.full)
		_strand(out, q.at + UP * 0.071 - z * 0.43, q.at + UP * 0.071 + z * 0.43, 8, 0.075, 0.0, not c.full)
	if c.coat > 0.0:
		var tip: Vector3 = c.ev.caster.tip()
		_comb(out, tip, x, UP, 0.153, c.full)
		_strand(out, tip, tip - z * 0.37 - UP * 0.11, 8, 0.058, 0.046)
	for g: Dictionary in c.glints:
		var r := 0.19 if c.quiet else clampf((c.age - g.start) * 1.6, 0.09, 0.62)
		for i in 8:
			var at: Vector3 = g.at + z.rotated(UP, TAU * i / 8.0) * r + UP * sin(PI * r * 1.6) * (0.22 + 0.15 * (i % 3))
			_put(out, at, 0.12 - r * 0.10, BUBBLE if i % 2 else HONEY, 1.1)
