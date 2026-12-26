extends RefCounted
## Plump charcoal thunderheads with a cold blue underbelly. Each drop
## stretches in flight and breaks in two at the brim. No floor decal.
const UP := Vector3.UP
const INK := Color("15182d")
const SHALE := Color("343951")
const LILAC := Color("626486")
const TOP := Color("989cbb")
const DEEP := Color("20578a")
const DROP := Color("60b5ea")
const PEARL := Color("bdeeff")
const DARK := [INK, SHALE, LILAC]
const WATER := [DEEP, DROP, PEARL]


static func sheen() -> Dictionary:
	return {"kind": "plaster", "colors": [INK, SHALE, DEEP, DROP], "cold": [DEEP, SHALE], "emit": 0.0,
		"size": 0.05, "fill": 0.14, "climb_s": 0.1, "burn_s": 0.14, "linger_s": 1.17, "top": 0.75, "run_m": 0.38}


## An inverted teardrop. Its two tails twist out of phase and a ripple
## opens only at close range. A Light deflection shows the whole braid.
static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var tip := Vector3(0.0, -0.08, -0.08)
	var open := bool(look.bright)
	for i in 16:
		var a := TAU * i / 16.0
		var p := tip + Vector3(0.126 * sin(a) * (1.2 - 0.42 * cos(a)), 0.138 + 0.19 * cos(a), 0.04 * sin(a + t * 8.0))
		out.append(VoxelShape.cube(p, 0.094, PEARL if open else INK, 0.0))
	out.append(VoxelShape.cube(tip + UP * 0.059, 0.11, DROP, 0.0, 0.83, 0.85))
	for i in 21:
		var u := i * 0.05
		var a := 11.8 * u - t * 9.5
		var spine := Vector3(0, 0.23 * u, minf(1.16, speed * t) * u)
		var tail := Vector3(sin(a), cos(a), 0) * (0.089 + 0.09 * u)
		for side in [-1.0, 1.0]:
			var p := spine + tail * float(side)
			out.append(VoxelShape.cube(p, 0.088 - u * 0.058, DROP if open else DARK[i % 3], 0.0))
			if (open or look.haze) and i % 2 == 0:
				out.append(VoxelShape.cube(p + tail * float(side) * 0.91, 0.044, TOP if i % 4 else PEARL, 0.0))
	return out


static func _cloud(out: Array, at: Vector3, t: float, w: float, swell: float, lean: Vector3) -> void:
	var drift := lean * 0.15 + Vector3(cos(t * 1.9), 0.0, sin(t * 1.4)) * 0.04
	# Four offset lobes, the tallest just off centre. Broad and flat
	# below, then a broken row of silver-lit ridges along the top.
	for x in range(-4, 5):
		var side := float(x) * 0.25
		var height := 1 + int(x >= -3 and x <= 1) + int(x == -1 or x == 0) + int(x == 3)
		var wobble := 0.029 * sin(t * 4.5 + side * 4.4)
		for z in range(-2, 3):
			if absi(x) + absi(z) >= 6:
				continue
			var layer := maxi(0, height - absi(z))
			for y in range(layer + 1):
				var shade := INK if y == 0 else SHALE
				if y == layer and layer > 0:
					shade = TOP if y >= 2 and z != 1 else LILAC
				var offset := Vector3(side * w, 0.139 * y + wobble, z * w * 0.287)
				offset += drift * (0.4 + 0.35 * y)
				var sz := maxf(w * 0.292, 0.138)
				out.append(VoxelShape.cube(at + offset * swell, sz * swell, shade, 0.0, 0.79))
	for i in 10:
		var a := i * 2.39
		var p := Vector3(sin(a) * w * 0.82, -0.074 - 0.033 * sin(t * 9.0 + a), cos(a) * w * 0.47)
		out.append(VoxelShape.cube(at + p * swell, 0.083 * swell, DEEP, 0.0, 0.9, 0.8))


static func _rain(out: Array, at: Vector3, t: float, w: float, depth: float, n: int, lean: Vector3) -> void:
	for i in n:
		var a := i * 2.399
		var dist := w * sqrt(fposmod(i * 0.437 + 0.23, 1.0))
		var u := fposmod(t * (1.8 + 0.24 * sin(a)) + i * 0.527, 1.0)
		var offset := Vector3(cos(a), 0, sin(a)) * dist
		var fall := u * (0.57 + 0.43 * u)
		var p := at + offset + lean * (0.22 - fall) - UP * (0.072 + depth * fall)
		var sz := 0.032 + 0.012 * sin(a)
		if u < 0.89:
			out.append(VoxelShape.cube(p, sz, PEARL if i % 4 == 0 else DROP, 0.0, 0.88, 0.95))
			out.append(VoxelShape.cube(p + UP * sz, sz * 0.81, DEEP, 0.0, 0.83, 0.8))
		else:
			var jump := (u - 0.89) / 0.11
			var brim := at + offset - UP * depth * 0.91 - lean * 0.76
			for side in [-1.0, 1.0]:
				var flit := offset.normalized() * float(side) * jump * 0.103 + UP * 0.072 * sin(PI * jump)
				out.append(VoxelShape.cube(brim + flit, sz * 0.77, PEARL, 0.0, 0.71, 0.93))


static func _squall(out: Array, q: Dictionary, u: float) -> void:
	var ring: bool = q.kind in ["ring", "puff"]
	for i in 36:
		var a := i * 2.399
		var axis := Vector3(cos(a), 0, sin(a))
		var p: Vector3 = q.at + axis * float(q.r) * (u if ring else 0.78)
		var sz := 0.094 * (1.0 - u * 0.72)
		if q.kind == "snow":
			p += UP * (-1.62 * u + 0.24 * sin(a * 3.0)) + Vector3.RIGHT * sin(u * 10.0 + a) * 0.15
			for arm: Vector3 in [Vector3.ZERO, UP, -UP, Vector3.RIGHT, Vector3.LEFT]:
				out.append(VoxelShape.cube(p + arm * sz * 0.69, sz * 0.58, PEARL, 0.0))
		else:
			p += UP * (0.28 * sin(3.1 * a) + u * 0.52)
			if not ring:
				p += (q.dir as Vector3) * u * 1.48
			out.append(VoxelShape.cube(p, sz * (1.63 if q.kind == "puff" else 1.12), DARK[i % 3], 0.0))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for q: Dictionary in c.showers:
		if not is_instance_valid(q.f) or not is_instance_valid(q.f.torso):
			continue
		var lean: Vector3 = (q.f.torso.linear_velocity as Vector3).slide(UP).limit_length(5.0) * 0.088
		var scale := clampf((t - float(q.born)) * 5.8, 0.24, 1.0) * clampf((float(q.ends) - t) * 6.0, 0.21, 1.0)
		_cloud(out, q.at, t, 0.56, scale, -lean)
		_rain(out, q.at, t, 0.42 * scale, float(c.cfg.follow_m) * 0.73, 28, -lean)
	for q: Dictionary in c.posts:
		var spread: bool = c.spec.form == "raise"
		var w := 0.89 if spread else 0.41
		var when := t + (q.at as Vector3).x * 0.23 + (q.at as Vector3).z * 0.23
		_cloud(out, q.at, when, w, clampf(t * 4.6, 0.24, 1.0), Vector3.ZERO)
		if spread:
			for side in 5:
				var a := side * TAU / 5.0 + t * 0.28
				var pos: Vector3 = q.at + Vector3(cos(a), -0.12, sin(a)) * 1.21
				_cloud(out, pos, t + a, 0.82, clampf(t * 2.9, 0.14, 1.0), Vector3.ZERO)
		_rain(out, q.at, when, float(q.r) if spread else 0.62, float(c.cfg.height_m), 126 if spread else 25, Vector3.ZERO)
	for q: Dictionary in c.squalls:
		_squall(out, q, (t - float(q.born)) / float(c.cfg.flake_s))
	if not c.trap.is_empty():
		# A dry crescent of slate over three buried drops.
		for i in range(-9, 10):
			var a := i * 0.22
			var p: Vector3 = c.trap.at + Vector3(sin(a), 0.04, cos(a)) * 0.63
			out.append(VoxelShape.cube(p, 0.166 - 0.011 * absi(i), SHALE, 0.0))
		for i in range(-1, 2):
			for j in 5:
				var p: Vector3 = c.trap.at + Vector3(0.21 * i, 0.032 + 0.03 * sin(t * 5.1), 0.04 - j * 0.076)
				out.append(VoxelShape.cube(p, 0.102 - 0.014 * j, DROP if t > float(c.trap.arm) else INK, 0.0))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var count := clampi(ceili(a.distance_to(b) / 0.081), 2, 199)
		for i in count:
			var u := i / float(count)
			var v := 0.067 * sin(20.0 * u - t * 8.0)
			out.append(VoxelShape.cube(a.lerp(b, u) + UP * v, 0.11, INK, 0.0))
			out.append(VoxelShape.cube(a.lerp(b, u) - UP * v, 0.061, DROP, 0.0))
