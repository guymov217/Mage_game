extends RefCounted
## A braided wave unravels into crimson plumes. A rough split boulder
## opens on a dark heart. No billboards and no screen-space overlays.
const UP := Vector3.UP
const Zone := preload("res://scripts/duel/pairs/floor_zone.gd")
const BLUE := Color("2584be")
const TIDE := Color("3cc6cc")
const FOAM := Color("cefffb")
const RED := Color("b31643")
const PINK := Color("ff7184")
const HEART := Color("8b172f")
const PURPLE := Color("4b1e50")
const EARTH := Color("995b3b")
const SHALE := Color("54323a")
const GOLD := Color("f9bb60")
const WATER := [BLUE, TIDE, FOAM, Color("5cb3ec")]
const ROCK := [EARTH, SHALE, Color("bd8651"), GOLD]


static func pay(wet: bool) -> Dictionary:
	return {"kind": "plaster", "colors": WATER if wet else [SHALE, EARTH, PURPLE, HEART],
		"cold": [TIDE, BLUE] if wet else [PURPLE, SHALE], "fill": 0.11, "size": 0.051, "top": 0.92,
		"climb_s": 0.15, "burn_s": 0.28, "linger_s": 0.59, "emit": 0.49 if wet else 0.19}


static func _pebble(out: Array, at: Vector3, r: float, t: float) -> void:
	out.append(VoxelShape.cube(at, r * 1.55, HEART, 0.69))
	for i in 9:
		var axis := Vector3.RIGHT.rotated(UP, TAU * i / 9.0 + t)
		var p := at + axis * r * 0.89 + UP * r * sin(2.11 * i + t) * 0.55
		out.append(VoxelShape.cube(p, r * (0.61 + 0.31 * absf(sin(i * 2.9))), ROCK[i % 3], 0.19))
		if i % 3 == 0:
			out.append(VoxelShape.cube(p + axis * r * 0.32 + UP * r * 0.35, r * 0.38, GOLD, 0.53))


static func _wake(out: Array, at: Vector3, d: Vector3, length: float, r: float, t: float, red := false) -> void:
	var side := d.cross(UP).normalized()
	if side.length_squared() < 0.5:
		side = Vector3.RIGHT
	var n := clampi(ceili(length / maxf(0.02, r * 0.74)), 5, 96)
	for i in n:
		var u := float(i) / n
		var axis := side.rotated(d, t * 3.7 - u * 7.67)
		var tip := at + d * length * u
		var edge := r * (1.11 - u * 0.45)
		out.append(VoxelShape.cube(tip + axis * r * 0.34, edge, BLUE if not red else RED, 0.26, 1.0, 0.82))
		out.append(VoxelShape.cube(tip - axis * r * 0.45, edge * 0.77, TIDE if not red else PINK, 0.52, 1.0, 0.85))
		if i % 2 == 1:
			out.append(VoxelShape.cube(tip + axis * r * 0.88, edge * 0.39, FOAM, 0.73))


static func flying(t: float, _speed: float, wet: bool, calm: bool) -> Array:
	var out := []
	if calm:
		t = 0.0
	if wet:
		_wake(out, Vector3.FORWARD * 0.28, Vector3.BACK, 1.13, 0.183, t)
		_wake(out, Vector3.UP * 0.13, Vector3(0.0, 0.29, 1.0).normalized(), 0.57, 0.069, t + 0.81)
	else:
		_pebble(out, Vector3.ZERO, 0.237, t * 3.7)
		for i in 5:
			var drift := Vector3.RIGHT.rotated(Vector3.BACK, t * 3.1 + TAU * i / 5.0)
			out.append(VoxelShape.cube(drift * 0.19 + Vector3.BACK * (0.19 + i * 0.095), 0.089 - i * 0.008, ROCK[i % 4], 0.38))
	return out


static func _gate(out: Array, at: Vector3, side: Vector3, d: Vector3, h: float, t: float, wet: bool) -> void:
	if wet:
		# An S-shaped cascade bearing a foamy curl and a little red fish.
		for s in range(-1, 2):
			for i in 16:
				var u := i / 15.0
				var bend := sin(5.89 * u + t * 1.74)
				var pos := at + side * (bend * 0.115 + 0.121 * s) + UP * h * u - d * (u * u * 0.19)
				var crest := posmod(i + floori(t * 8.0), 7) == 0
				out.append(VoxelShape.cube(pos, 0.152 if s == 0 else 0.119, FOAM if crest else WATER[s + 1], 0.29, 1.0, 0.88))
				if s == 0 and i in [5,6,7]:
					out.append(VoxelShape.cube(pos - d * 0.093, 0.093, PINK if i == 5 else RED, 0.76))
		for i in 8:
			var a := i * 0.39
			var tip := at + side * (0.166 - 0.22 * cos(a)) + UP * h * (0.98 + sin(a) * 0.107) - d * 0.19
			out.append(VoxelShape.cube(tip, 0.137 - 0.007 * i, FOAM if i % 3 == 0 else TIDE, 0.66))
	else:
		# A low brick shoulder, a stepped crown and a ruby fault.
		for j in 5:
			var y := h * (j + 0.5) / 5.0
			for i in range(-1, 2):
				var x := i * 0.247 + sin(j * 2.1) * 0.028
				if j == 4 and i == 0:
					continue
				out.append(VoxelShape.cube(at + UP * y + side * x, 0.321, ROCK[(j + i + 2) % 3], 0.11))
		for s: float in [-1.0,1.0]:
			for i in 13:
				var pos := at + UP * h * (0.14 + i * 0.052) + side * sin(i * 1.29) * 0.043
				out.append(VoxelShape.cube(pos + d * s * 0.154, 0.084, GOLD if i % 5 == 0 else HEART, 0.73))
		_pebble(out, at + UP * h * 0.83, 0.144, t * 0.32)


static func _time(c: Node) -> float:
	return 0.0 if is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion) else float(c.age)


static func paint(c: Node, out: Array) -> void:
	var t := _time(c)
	var wet := bool(c.fluid)
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for post: Dictionary in c.posts:
		var h := float(c.cfg.post_h) * (0.19 + 0.81 * smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
		_gate(out, post.at, side, d, h, t, wet)
	if not c.wave.is_empty():
		for i in 17:
			var dir := d.rotated(UP, TAU * i / 17.0)
			var point: Vector3 = c.wave.at + dir * c.wave.r + UP * (sin(i * 3.72) * 0.24)
			if wet:
				_wake(out, point, (-dir + UP * sin(3.2 * i)).normalized(), 0.53, 0.142, t + i)
			else:
				_pebble(out, point, 0.145, t * 4.2 + i)
	if not c.jet.is_empty():
		var line: Vector3 = c.jet.dir
		var length: float = c.jet.from.distance_to(c.jet.to)
		if wet:
			_wake(out, c.jet.from, line, length, 0.157, t)
		else:
			var count := clampi(ceili(length / 0.44), 2, 42)
			for i in count:
				var u := (i + fposmod(t * 17.0, 1.0)) / count
				var pos: Vector3 = c.jet.from + line * length * u
				_pebble(out, pos, 0.11, i + t)
	if not c.trap.is_empty():
		var base: Vector3 = c.trap.at + UP * 0.067
		for i in 7:
			var axis := d.rotated(UP, i * TAU / 7.0)
			var heel := base + axis * float(c.trap.r) * 0.69
			if wet:
				_wake(out, heel, axis.rotated(UP, 2.63), float(c.trap.r) * 0.71, 0.096, t + i, true)
				_wake(out, heel, axis.rotated(UP, 1.81), 0.47, 0.114, t)
			else:
				_pebble(out, heel, 0.16, i)
				for j in 8:
					var cut := base.lerp(heel, j * 0.125) + axis.cross(UP) * sin(j * 1.51) * 0.055
					out.append(VoxelShape.cube(cut, 0.092, HEART if j % 4 else GOLD, 0.47))
	if c.spring.is_finite():
		var high := 0.16 + smoothstep(0.0, float(c.cfg.rise_s), float(c.age))
		for i in 7:
			var axis := side.rotated(UP, TAU * i / 7.0)
			if wet:
				for j in 23:
					var u := j / 22.0
					var p: Vector3 = c.spring + axis * (0.11 + u * u * 0.75) + UP * high * (u * 4.04 - u * u * 2.64)
					out.append(VoxelShape.cube(p, 0.132, PINK if j % 7 == i else WATER[j % 4], 0.49))
			else:
				for j in 4:
					var p: Vector3 = c.spring + axis * (0.21 + 0.073 * j) + UP * high * (0.21 + j * 0.36)
					out.append(VoxelShape.cube(p, 0.45 - j * 0.048, ROCK[(j + i) % 4], 0.15))
		if not wet:
			_pebble(out, c.spring + UP * high * 1.76, 0.194, t)
	if c.coat > 0.0:
		for s: String in ["R","L"]:
			if not c.source.arm.has(s):
				continue
			var p: VoxelPart = c.source.arm[s].fore
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			var base: Vector3 = c.source.hand_world(s)
			if wet:
				for i in 3:
					_wake(out, base + side * (i - 1) * 0.11, UP, 0.29, 0.148, t + i * 0.21, i == 1)
			else:
				_pebble(out, base, 0.175, t * 0.7)


static func scent(c: Node, out: Array) -> void:
	var t := _time(c)
	for k: Vector2i in c.pool.cells:
		var at: Vector3 = c.pool.place(k)
		var n := int(c.pool.cells[k].n)
		out.append(VoxelShape.cube(at - UP * 0.083, 0.204, BLUE if n % 3 else TIDE, 0.16, 1.0, 0.7))
		if n % 6 == 0:
			out.append(VoxelShape.cube(at + UP * 0.024, 0.046 + sin(n + t) * 0.01, FOAM, 0.61))
	for r: Dictionary in c.ink.values():
		for i in 39:
			var reach := i * 0.028
			var tip: Vector3 = r.at + Vector3.RIGHT.rotated(UP, i * 0.19 + t) * reach
			var key := Zone.key_of(tip)
			if c.pool.cells.has(key):
				tip.y = float(c.pool.cells[key].y) + 0.039
				out.append(VoxelShape.cube(tip, 0.132 - reach * 0.057, RED if i % 4 else PINK, 0.47))
	for row: Dictionary in c.trails.values():
		if not is_instance_valid(row.p):
			continue
		var pos: Vector3 = row.p.to_global(row.local)
		for s: float in [-1.0, 1.0]:
			for i in 11:
				var k := i / 11.0
				var p := pos + Vector3.RIGHT.rotated(UP, t * 3.2 + k * 4.0) * s * 0.17 - UP * k * 0.34
				out.append(VoxelShape.cube(p, 0.082 - k * 0.037, RED if i % 3 else FOAM, 0.71))


static func swelling(c: Node, out: Array) -> void:
	var t := _time(c)
	for row: Dictionary in c.marks.values():
		if not is_instance_valid(row.p):
			continue
		var p: VoxelPart = row.p
		var base: Vector3 = row.local
		var radial := base.normalized()
		if radial.is_zero_approx():
			radial = Vector3.FORWARD
		var side := radial.cross(UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		var along := radial.cross(side)
		var r := float(c.cfg.bruise_m) * (0.52 + 0.48 * smoothstep(0.0, 0.42, float(c.age) - float(row.born)))
		for x in range(-3, 4):
			for y in range(-3, 4):
				var dist := Vector2(x, y).length()
				if dist > 3.1:
					continue
				var bump := 0.076 + 0.011 * sin(6.0 * t) - 0.013 * dist
				var at := base + side * x * r * 0.31 + along * y * r * 0.31 + radial * bump
				var tint := HEART if dist < 1.8 else PURPLE
				if float(row.breach) >= 0.0 and absf(x - sin(y * 1.7)) <= 0.61:
					tint = PINK
				out.append(VoxelShape.cube(p.to_global(at), r * 0.38, tint, 0.24))
