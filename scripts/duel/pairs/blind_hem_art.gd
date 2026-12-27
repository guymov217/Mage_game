extends RefCounted
## A black needle with an ivory eye draws an oxblood thread behind it.
## The tapestry breathes in alternating pleats. Stitch marks pull together,
## then a wine-coloured blot climbs the fabric from underneath.
const UP := Vector3.UP
const INK := [Color("151023"), Color("302142"), Color("564065"), Color("82698b")]
const THREAD := Color("ce6174")
const BONE := Color("e7dabd")
const WINE := [Color("361526"), Color("5f203d"), Color("852d49")]


static func silk() -> Dictionary:
	return {"kind": "plaster", "colors": INK, "cold": [INK[0], INK[2]], "emit": 0.0,
		"size": 0.049, "fill": 0.088, "climb_s": 0.23, "burn_s": 0.28, "linger_s": 0.37,
		"top": 0.88, "run_m": 0.13, "sheen": 0.46}


static func _needle(out: Array, tip: Vector3, axis: Vector3, side: Vector3, scale_: float, pale: bool) -> void:
	for i in 15:
		var x := float(i) / 14.0
		var at := tip + axis * x * scale_
		var r := minf(0.11, 0.043 + 0.018 * i) * scale_
		var width := (0.112 * sin((x - 0.61) * 8.0) if x > 0.61 else 0.0) * scale_
		out.append(VoxelShape.cube(at + side * width, r, BONE if pale or i == 0 else INK[0], 0.0))
		out.append(VoxelShape.cube(at - side * maxf(width, r * 0.55), r * 0.74, BONE if i > 9 else INK[3], 0.0))


static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	var side := Vector3(cos(t * 5.1), sin(t * 5.1), 0)
	_needle(out, Vector3.FORWARD * 0.43, Vector3.BACK, side, 1.04, look.bright)
	for i in 23:
		var x := i / 22.0
		var a := x * TAU * 1.24 + t * 5.1
		var wing := Vector3(cos(a), sin(a), 0)
		var at := Vector3.BACK * (0.37 + x * minf(1.14, speed * t)) + wing * 0.34 * sin(x * PI)
		out.append(VoxelShape.cube(at, 0.096 - 0.054 * x, THREAD if i < 6 else INK[i % 3], 0.0))
		if look.haze or look.bright:
			out.append(VoxelShape.cube(at - wing * 0.16, 0.046, BONE, 0.0, 0.53))
	return out


static func _curtain(c: Node, out: Array, at: Vector3, i: int) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var forward: Vector3 = c.flat_aim()
	var raised: bool = c.spec.form == "raise"
	var axis := UP if raised or i % 2 == 0 else -UP
	var h := 2.1 if raised else (1.57 if i % 2 == 0 else 1.05)
	if not raised:
		h *= lerpf(0.24, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
	var tip := at - axis * h * 0.47 + UP * 0.048 * sin(c.age * 3.0 + i)
	_needle(out, tip, axis, side, h, false)
	for k in (3 if raised else 1):
		var radial := side.rotated(UP, TAU * k / 3.0)
		var depth := radial.cross(UP)
		for j in 27:
			var u := j / 26.0
			var wave := 0.114 * cos(u * TAU * 1.35 + i + 2.1 * c.age)
			var x := (0.84 if not raised else 1.09) * sin(PI * u * 0.5)
			var y := (0.35 + 0.49 * cos(PI * u) - 0.82 * sin(PI * u)) * h
			if raised:
				y = 0.86 - 1.85 * u
			elif i == int(c.cfg.wall_n) - 1:
				x *= -0.47
			var p := at + radial * x + UP * y + depth * wave
			for l in 3:
				out.append(VoxelShape.cube(p + UP * 0.113 * l, 0.138, INK[l], 0.0))
			if j % 3 == 0:
				out.append(VoxelShape.cube(p + forward * 0.071, 0.078, BONE if j % 6 == 0 else THREAD, 0.0))


static func _thread(out: Array, a: Vector3, b: Vector3, side: Vector3, age: float) -> void:
	var n := clampi(ceili(a.distance_to(b) * 11.0), 12, 144)
	for i in n:
		var u := float(i) / n
		var p := a.lerp(b, u)
		var bend := side * sin(19.0 * u + 6.0 * age) * sin(PI * u)
		out.append(VoxelShape.cube(p + bend * 0.131, 0.105, INK[i % 3], 0.0))
		if i % 3 != 0:
			out.append(VoxelShape.cube(p - bend * 0.115, 0.063, THREAD, 0.0))


static func _stain(c: Node, out: Array, e: Dictionary) -> void:
	if not is_instance_valid(e.p):
		return
	var elapsed: float = c.age - e.born
	var n: Vector3 = e.p.global_transform.basis.orthonormalized() * e.normal
	var side := n.cross(UP).normalized()
	if side.is_zero_approx():
		side = c.flat_aim()
	var rise := n.cross(side).normalized()
	var at: Vector3 = e.p.to_global(e.lip) + n * 0.038
	if elapsed < float(c.cfg.flutter_s):
		var u := elapsed / float(c.cfg.flutter_s)
		for j in 14:
			var x := j / 13.0 - 0.5
			var fold := n * 0.115 * sin(PI * u) * cos(4.6 * x)
			var p := at + (side + rise * 0.47) * x * (0.67 - 0.59 * u) + fold
			out.append(VoxelShape.cube(p, 0.078, INK[j % 3], 0.0))
			if j % 2 == 0:
				out.append(VoxelShape.cube(p + rise * 0.054, 0.046, BONE, 0.0))
	if not e.seen:
		return
	var spread := smoothstep(0.0, 0.32, elapsed - float(c.cfg.stain_s))
	var size := (1.0 - smoothstep(float(c.cfg.fade_s) - 0.37, float(c.cfg.fade_s), elapsed)) * 0.039
	for j in 34:
		var x := float(j % 7 - 3) * 0.026
		var y := (float(floori(j / 7.0)) - 2.0) * 0.026 + 0.42 * x + sin(j * 4.13) * 0.013
		out.append(VoxelShape.cube(at + (side * x + rise * y) * spread, size, WINE[j % 3], 0.0))


static func paint(c: Node, out: Array) -> void:
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	for i in c.seams.size():
		_curtain(c, out, c.seams[i].at, i)
	if not c.trap.is_empty():
		var stem: Vector3 = c.trap.at + UP * 0.053
		for z in [-1.0, 1.0]:
			_needle(out, stem - way * 0.79 * z, (way * z + side * 0.46).normalized(), side, 1.44, false)
		_thread(out, stem - side * 0.69, stem + side * 0.69, way, c.age)
	if not c.jet.is_empty():
		_thread(out, c.jet.from, c.jet.to, side, c.age)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				_needle(out, p.global_position + way * 0.41, -way, UP, 0.76, false)
	if c.spec.form in ["nova", "burst"] and c.age < float(c.cfg.flutter_s):
		var burst: bool = c.spec.form == "burst"
		var stem: Vector3 = c.ev.tip if burst else c.feet_point() + UP
		var u: float = c.age / c.cfg.flutter_s
		var r: float = c.cfg.burst_m if burst else c.cfg.nova_m
		var a := deg_to_rad(float(c.cfg.fan_deg)) if burst else PI
		for i in 11:
			var d := way.rotated(UP, a * (i / 5.5 - 1.0))
			var tip := stem + d * r * u + UP * 0.23 * sin(i * 1.67)
			_needle(out, tip, -d, UP, 0.83 - 0.49 * u, false)
	for spot: Dictionary in c.stains:
		_stain(c, out, spot)
