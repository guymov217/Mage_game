extends RefCounted
## Slate slabs, split ivory ribs and two points of light deep in the skull.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const Guard := preload("res://scripts/duel/pairs/ossuary_guard.gd")
const STONE := [Color("343645"), Color("585e69"), Color("879098"), Color("b8c0b5")]
const BONE := [Hands.BONE, Hands.IVORY, STONE[2]]
const EYE := Color("7dffc0")
const DARK := Color("11252a")
const UP := Vector3.UP


static func _block(out: Array, at: Vector3, m: float, c: Color, emit := 0.0) -> void:
	out.append(VoxelShape.cube(at, m, c, emit, 1.0, 0.14))


static func _skull(out: Array, at: Vector3, face: Vector3, k: float, glow: float) -> void:
	var side := face.cross(UP)
	_block(out, at, k * 0.405, Hands.BONE)
	for n in range(-2, 3):
		var left := side * n * 0.093 * k
		_block(out, at + left + UP * k * (0.19 - absf(n) * 0.029), 0.124 * k, Hands.IVORY)
		_block(out, at + left + face * k * 0.209 + UP * k * 0.066, 0.104 * k, Hands.IVORY)
		if absi(n) < 2:
			_block(out, at + left + face * k * 0.19 - UP * k * 0.205, 0.077 * k, Hands.IVORY)
	for x: float in [-1.0, 1.0]:
		var eye := at + k * (side * x * 0.108 + face * 0.212 - UP * 0.036)
		_block(out, eye, 0.13 * k, DARK)
		_block(out, eye + face * k * 0.063, 0.076 * k, EYE, glow)
		_block(out, eye + k * (side * x * 0.079 - UP * 0.097), 0.088 * k, Hands.BONE)
	_block(out, at + k * (face * 0.221 - UP * 0.104), 0.066 * k, DARK)


## Stone diamond point. The split shaft carries a rotating cage of ribs.
static func spear(t: float, _speed: float) -> Array:
	var out := []
	var way := Vector3.FORWARD
	for i in 13:
		var at := way * (0.18 - i * 0.083)
		var d := UP.rotated(way, t * 3.4 + i * 0.22)
		for x: float in [-1.0, 1.0]:
			_block(out, at + d * x * 0.047, 0.093, Hands.IVORY if i % 3 else Hands.BONE)
		if i % 3 == 0:
			_block(out, at, 0.13, STONE[0])
			_block(out, at + d.cross(way) * 0.068, 0.065, EYE, 0.65)
	for n in 4:
		var radial := UP.rotated(way, t * 3.4 + n * PI * 0.5)
		for i in 6:
			var u := i / 5.0
			var at := radial * (0.14 + sin(u * PI) * 0.154) + way * (0.15 - u * 0.51)
			_block(out, at, 0.121 - u * 0.066, Hands.BONE if i < 2 else Hands.IVORY)
		for i in 4:
			_block(out, way * (0.12 + 0.095 * i) + radial * (0.137 - 0.039 * i), 0.135 - i * 0.021, STONE[(n + i) % 3])
	_block(out, way * 0.15, 0.26, STONE[1])
	_block(out, way * 0.33, 0.115, STONE[3])
	return out


static func _guard(c: Node, g: Guard, out: Array) -> void:
	var k := g.k
	var d := g.way
	var right := d.cross(UP)
	var foot := g.global_position
	var low := (1.0 - g.standing) * g.full.y
	var hub := foot + UP * (1.41 * k - low)
	var wind := g.wind / float(c.cfg.wind_s)
	var lift := sin(PI * (1.0 - wind) * 0.69) if wind > 0.0 else 0.0
	var punch := 1.0 - smoothstep(0.0, 0.28, float(c.cfg.retry_s) - g.pause)
	var swing := sin(g.stride) * (1.0 - lift)
	for x: float in [-1.0, 1.0]:
		var boot := foot + k * (right * x * 0.29 + d * swing * x * 0.21 + UP * (0.18 + maxf(0.0, cos(g.stride) * x) * 0.09))
		var hip := hub + (right * x * 0.23 - UP * 0.51) * k
		for i in 4:
			var at := boot.lerp(hip, i / 3.0) + d * maxf(0.0, 1.0 - g.standing) * k * 0.4
			_block(out, at, (0.42 if i == 0 else 0.35) * k, STONE[(i + 1) % 3])
		_block(out, boot + d * 0.22 * k, 0.31 * k, STONE[2])
		for y in 3:
			_block(out, hub + k * (UP * (y - 1) * 0.37 + right * x * 0.233), 0.51 * k, STONE[y])
		var shoulder := hub + k * (right * x * 0.581 + UP * 0.339)
		var wrist := shoulder + k * (-UP * 0.73 - d * swing * x * 0.25)
		if x > 0.0:
			wrist += k * (UP * (lift * 1.24 + punch * 0.25) + d * (punch * 1.25 - lift * 0.27) - right * punch * 0.42)
		var elbow := shoulder.lerp(wrist, 0.45) + (right * x * 0.15 - d * 0.11) * k
		_block(out, shoulder, 0.49 * k, STONE[2])
		_block(out, shoulder + UP * 0.196 * k, 0.34 * k, STONE[3])
		_block(out, elbow, 0.34 * k, STONE[1])
		for i in 4:
			var at := elbow.lerp(wrist, i / 3.0)
			_block(out, at, 0.335 * k, STONE[(i + 1) % 3])
			_block(out, at + k * right * x * 0.149, 0.14 * k, Hands.IVORY)
		_block(out, wrist, 0.434 * k, STONE[1])
		for i in 3:
			_block(out, wrist + k * (d * 0.214 + right * (i - 1) * 0.132), 0.137 * k, Hands.BONE)
		# Pale hoops curve across a darker breastplate and round the back.
		for i in 4:
			for j in 6:
				var a := j / 5.0 * 1.74 + 0.11
				var at := hub + k * (right * x * sin(a) * (0.433 + 0.029 * i) + d * cos(a) * 0.42 + UP * (0.19 * i - 0.31 + 0.085 * sin(a)))
				_block(out, at, (0.145 + i * 0.007) * k, Hands.IVORY if j < 4 else Hands.BONE)
	for i in 6:
		_block(out, hub + k * (d * 0.408 + UP * (i * 0.16 - 0.37)), 0.174 * k, Hands.BONE)
	_block(out, hub + d * 0.49 * k, 0.13 * k, EYE, 0.6 + lift * 0.41)
	_skull(out, hub + k * (UP * 0.698 + d * 0.19), d, k * 1.31, 1.0 + lift * 0.2)
	if g.origin.is_finite() and g.standing < 1.0 and c.age < float(c.cfg.rise_s):
		for i in 7:
			var t := clampf(g.standing * 1.4 - i * 0.069, 0.0, 1.0)
			_block(out, g.origin.lerp(hub, t) + UP * sin(PI * t) * 0.96, 0.124, Hands.IVORY, 0.27)


## Alternating low niches and tall, double-faced skull columns.
static func _bay(g: Guard, out: Array) -> void:
	var side := g.way.cross(UP)
	var top := g.box.size.y
	var base := g.global_position
	var w := g.full.x
	var cell := w / 3.0
	for y in ceili(top / cell):
		for x in range(-1, 2):
			var at := base + side * x * cell + UP * minf(top, cell * (0.5 + y))
			_block(out, at, cell, STONE[(g.number + y + x + 3) % 3])
		for sign_z: float in [-1.0, 1.0]:
			var p := base + UP * minf(top, cell * (0.57 + y)) + g.way * sign_z * cell * 0.54
			if y % 2 == 0:
				for i in range(-2, 3):
					_block(out, p + side * cell * i * 0.47, cell * (0.63 if absi(i) == 2 else 0.46), Hands.BONE)
	for d: Vector3 in [g.way, -g.way]:
		var at := base + UP * (top - w * 0.25) + d * 0.22
		_skull(out, at, d, w * 1.37, 0.78)
		if g.number % 2 == 0:
			for x: float in [-1.0, 1.0]:
				for i in 4:
					var tip := at + w * (UP * i * 0.153 + side * x * (0.47 - 0.015 * i * i))
					_block(out, tip, w * (0.185 - i * 0.023), Hands.IVORY)


static func _jet(c: Node, out: Array) -> void:
	var jet: Dictionary = c.jet
	var d: Vector3 = jet.dir
	var axis := d.cross(UP).normalized()
	if axis.is_zero_approx():
		axis = Vector3.RIGHT
	var dist := (jet.to as Vector3).distance_to(jet.from)
	var n := maxi(1, ceili(dist / 0.149))
	for i in n:
		var u := (i + fposmod(c.age * 9.0, 1.0)) / n
		var turn := axis.rotated(d, i * 0.36 - c.age * 3.2)
		var at: Vector3 = jet.from + d * dist * u + turn * 0.068
		_block(out, at, 0.154, STONE[i % 3])
		if i % 2 == 0:
			for x: float in [-1.0, 1.0]:
				_block(out, at + turn * x * 0.13, 0.119, Hands.IVORY)
				_block(out, at + turn * x * 0.204 + d * 0.061, 0.082, Hands.BONE)
		else:
			_block(out, at + turn.cross(d) * 0.081, 0.078, EYE, 0.64)
	_block(out, jet.to, 0.3, STONE[2])


static func paint(c: Node, out: Array) -> void:
	for g: Guard in c.cover:
		if not is_instance_valid(g):
			continue
		if g.walks:
			_guard(c, g, out)
		else:
			_bay(g, out)
	if not c.jet.is_empty():
		_jet(c, out)
	if not c.wave.is_empty():
		var head := float(c.wave.head)
		for ray: Dictionary in c.fan:
			if head > float(ray.span) + 0.11:
				continue
			var at: Vector3 = ray.at + ray.dir * head
			var nova: bool = c.spec.form == "nova"
			Hands.hand(out, at + UP * 0.23 if nova else at, UP if nova else ray.dir, -ray.dir if nova else UP, 1.1, 0.28 if nova else 0.97)
			_block(out, at, 0.239, STONE[1])
	if not c.trap.is_empty():
		var ready: bool = c.age >= float(c.trap.arm)
		for i in 7:
			var d := Vector3.FORWARD.rotated(UP, i * TAU / 7.0)
			var at: Vector3 = c.trap.at + d * (float(c.trap.r) * 0.7)
			Hands.hand(out, at, UP, -d, 0.64, 0.39 if ready else 0.96)
			_block(out, at, 0.205, STONE[2])
			_block(out, at + UP * 0.13, 0.092, EYE, 0.88 if ready else 0.0)
	for g: Variant in c.claws:
		if not is_instance_valid(g) or g.done:
			continue
		for x: float in [-1.0, 1.0]:
			Hands.hand(out, g.anchor + UP * 0.15 + Vector3.RIGHT * x * 0.161, UP, -Vector3.RIGHT * x, 1.18, smoothstep(0.0, 0.19, g.age), x)
	for item: Dictionary in c.plates:
		var p: VoxelPart = item.part
		if not is_instance_valid(p):
			continue
		var wide := p.half_ext.x * 1.18
		for i in 4:
			for j in 12:
				var a := TAU * j / 12
				var at := p.to_global(Vector3(wide * cos(a), (i - 1.5) * p.half_ext.y * 0.43, (p.half_ext.z + 0.052) * sin(a)))
				_block(out, at, wide * 0.57, Hands.IVORY if i % 2 == 1 else STONE[(i + j) % 3])
