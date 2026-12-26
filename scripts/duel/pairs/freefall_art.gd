extends RefCounted
## A graphite eclipse on the flagstones. Its broken outer rim rises into
## a second dial. Three separate arrows run down each side of the shaft.
const UP := Vector3.UP
const MINT := Color("a6fff0")
const JADE := Color("1fefcc")
const DEEP := Color("08505a")
const DARK := Color("171428")
const SLATE := [Color("272139"), Color("483963"), Color("886aa0"), Color("423751")]


static func print_of() -> Dictionary:
	return {"kind": "plaster", "colors": [DEEP, JADE, MINT, SLATE[2]], "fill": 0.14,
		"size": 0.059, "emit": 0.49, "climb_s": 0.21, "burn_s": 0.27, "linger_s": 1.15, "top": 0.74}


static func chunk(t: float, speed: float) -> Array:
	var out := []
	var spin := Basis(Vector3(0.6, 0.0, 0.8), t * 5.9)
	for i in 3:
		for j in 3:
			for k in 3:
				if (i + 2 * j + k) % 7 != 0:
					var at := spin * (Vector3(i, j, k) - Vector3.ONE) * 0.082
					out.append(VoxelShape.cube(at, 0.086, SLATE[(i + j + 3 * k) % 4], 0.0))
	for i in 8:
		out.append(VoxelShape.cube(Vector3(0, 0, 0.15 + speed * 0.005 * i), 0.078 - 0.007 * i, JADE, 0.74))
	return out


static func _ray(turn: float) -> Vector3:
	return Vector3(cos(turn), 0.0, sin(turn))


static func _dial(out: Array, at: Vector3, r: float, t: float, k: float, upper: bool) -> void:
	var count := 48 if r > 0.9 else 32
	var size := minf(0.19, TAU * r / count * 1.16)
	for i in count:
		var a := TAU * i / count
		var p := _ray(a) * r
		var line := DEEP if i % 4 else MINT
		out.append(VoxelShape.cube(at + p, size, SLATE[1].lerp(line, k), k * (0.91 if i % 4 == 0 else 0.4)))
		var step := i % 8
		if step < 6:
			var arc := _ray(a + t * (0.73 if upper else -0.73))
			var point := arc * (r - size * 1.04)
			out.append(VoxelShape.cube(at + point, size * 0.81, DARK.lerp(JADE, k), k * 0.74))
		if step == 0:
			for j in 3:
				var tooth := p * (1.02 + j * 0.051) - UP * (j * 0.072 if upper else -j * 0.055)
				out.append(VoxelShape.cube(at + tooth, size * 0.82, MINT if j == 2 else DEEP, k * 0.65))


static func _shadow(out: Array, at: Vector3, r: float, age: float, k: float) -> void:
	var s := r / 6.0
	for i in range(-5, 6):
		for j in range(-5, 6):
			var d := i * i + j * j
			if d > 29 or (k > 0.7 and d < 14):
				continue
			var p := at + Vector3(i * s, -s * 0.48 + 0.012, j * s)
			var band := d > 15 and d < 23
			var color := SLATE[1] if band else DARK
			if band and sin(age * 7.0 + atan2(j, i) * 3.0) > 0.55:
				color = SLATE[2].lerp(DEEP, k)
			out.append(VoxelShape.cube(p, s * 1.01, color, 0.08))


static func _ladder(out: Array, at: Vector3, right: Vector3, r: float, h: float, t: float, k: float) -> void:
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var u := fposmod(i / 3.0 + t * (0.75 + k * 0.86), 1.0)
			var p := at + right * (side * r * 0.79) + UP * (0.12 + (h - 0.36) * (1.0 - u))
			var c := MINT if i == 0 else JADE
			out.append(VoxelShape.cube(p, 0.104, c, 0.88 * k))
			for sign_ in [-1.0, 1.0]:
				for j in [1, 2]:
					var step: Vector3 = (right * sign_ + UP) * (0.073 * j)
					out.append(VoxelShape.cube(p + step, 0.084, c if j == 1 else DEEP, 0.65 * k))


static func paint(c: Node, out: Array) -> void:
	var time: float = c.age
	var side: Vector3 = c.flat_aim().cross(UP)
	for w: Dictionary in c.wells:
		var t := time - float(w.born)
		var k := smoothstep(0.0, float(c.delay), t)
		var at: Vector3 = w.at
		var r := minf(float(w.r), 1.38)
		if c.spec.form in ["wall", "nova", "burst"]:
			r *= 0.66
		_shadow(out, at, r, t, k)
		_dial(out, at + UP * 0.067, r, t, k, false)
		var top: Vector3 = at + UP * (c.height * smoothstep(0.0, 0.39, t) + 0.09)
		_dial(out, top, r * (0.88 + 0.045 * sin(7.0 * t)), t, k, true)
		if w.soft:
			for i in 23:
				var u := fposmod(i * 0.71 + t, 1.0)
				out.append(VoxelShape.cube(at + _ray(i * 2.4) * r + UP * u, 0.094, Color("d383ff"), u))
		elif t > 0.12:
			_ladder(out, at, side, r, top.y - at.y, t, k)
	for drop: Dictionary in c.falling:
		if is_instance_valid(drop.f) and is_instance_valid(drop.f.torso):
			var centre: Vector3 = drop.f.torso.global_position
			for j in 18:
				var h := 0.09 * j
				var p := centre + _ray(j * 1.76 + time * 8.0) * 0.42 + UP * h
				out.append(VoxelShape.cube(p, 0.113 - 0.004 * j, JADE if j % 3 else MINT, 0.88))
	if not c.trap.is_empty():
		_shadow(out, c.trap.at, 0.74, time, 0.0)
		_dial(out, c.trap.at + UP * 0.036, 0.74, time, 0.33, false)
	if c.coat > 0.0 and is_instance_valid(c.source):
		_dial(out, c.source.torso.global_position + UP * (0.39 * sin(time * 3.8)), 0.55, time, 0.75, true)
	if not c.jet.is_empty():
		for i in 47:
			var u := fposmod(time * 1.75 + i / 47.0, 1.0)
			var p: Vector3 = c.jet.from.lerp(c.jet.to, u)
			out.append(VoxelShape.cube(p + UP * sin(u * 32.0 + time * 11.0) * 0.045, 0.068, MINT if i % 5 == 0 else DEEP, 0.63))
