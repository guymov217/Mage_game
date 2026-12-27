extends RefCounted
const UP := Vector3.UP
const ICE := [Color("2460ad"), Color("429bd8"), Color("75e2ee"), Color("d3fbff")]
const SAP := [Color("245a46"), Color("34894d"), Color("75c760"), Color("b6e87c")]
const MINT := Color("d2feb5")
const PEARL := Color("e4fff8")


static func mark(shell: bool) -> Dictionary:
	return {"kind": "plaster", "colors": ICE if shell else SAP, "cold": [ICE[2], ICE[3]], "emit": 0.31, "sheen": 0.76,
		"size": 0.071 if shell else 0.058, "fill": 0.26, "climb_s": 0.23, "burn_s": 0.31, "linger_s": 1.34, "top": 0.57 if shell else 0.41}


static func cube(out: Array, at: Vector3, size: float, color: Color, emit := 0.19) -> void:
	if size > 0.012:
		out.append(VoxelShape.cube(at, size, color, emit, 0.96, 0.85))


static func point(t: float, speed: float) -> Array:
	var out := []
	# Three cyan facets diverge from a needle tip. Pale living filaments
	# stream from their corners and fold into a single trailing braid.
	for k in 3:
		var a := k * TAU / 3.0 + t * 4.7
		var side := Vector3(cos(a), sin(a), 0)
		for j in 10:
			var u := j / 9.0
			var mid := Vector3.BACK * lerpf(-0.48, 0.17, u)
			cube(out, mid + side * u * 0.192, 0.063 + 0.057 * u, ICE[3 - k], 0.29)
			if j > 4:
				cube(out, mid + side * (u * 0.074), 0.091, ICE[0])
		for j in 9:
			var u := j / 8.0
			var q := side.rotated(Vector3.BACK, u * 2.65)
			var tip := Vector3.BACK * (0.2 + minf(t * speed, 0.84) * u)
			cube(out, tip + q * (0.21 - u * 0.14), 0.104 - 0.059 * u, MINT if j % 3 else SAP[1], 0.49)
	return out


static func husk(out: Array, centre: Vector3, age: float, layers: int, self_view: bool) -> void:
	# Open at the wearer's eye line. The ribs grow from the boots,
	# close like a seed capsule and reopen in the break particles.
	var reach := smoothstep(0.0, 0.24, age)
	for k in 10:
		var a := k * TAU / 10.0
		for j in 18:
			var u := j / 17.0
			if u > reach or (self_view and u > 0.55):
				break
			var width := sin(u * PI)
			var axis := Vector3.RIGHT.rotated(UP, a + u * (1.32 if k % 2 else -1.32))
			var q := centre + UP * (u * 2.04 - 1.02)
			var at := q + axis * (0.15 + width * 0.48)
			cube(out, at, 0.138 + width * 0.024, ICE[1 + (j + k) % 3] if k % 2 else SAP[2], 0.32)
			if j % 4 == 1:
				cube(out, at + axis * 0.096 + UP * 0.077, 0.113, PEARL if k % 2 else MINT, 0.63)
			if layers > 1 and (j % 2 == 0 or k % 2 == 1):
				cube(out, q + axis.rotated(UP, 0.33) * (0.24 + width * 0.51), 0.127, ICE[2], 0.54)


static func _spindles(c: Node, out: Array, t: float) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var grow := smoothstep(0.0, 0.29, t)
	for i in c.hedge.size():
		var foot: Vector3 = c.hedge[i]
		var height := (float(c.cfg.wall_h) - (0.68 if i % 2 else 0.0)) * grow
		for sign_ in [-1.0, 1.0]:
			for j in 18:
				var u := j / 17.0
				var at := foot + UP * height * u + side * float(sign_) * (0.042 + 0.237 * sin(u * PI))
				cube(out, at, 0.133, ICE[2] if u > 0.69 else ICE[(i + j) % 2], 0.27)
				if j % 3 == 1:
					cube(out, at + UP * 0.092 + side * float(sign_) * 0.074, 0.101, MINT, 0.37)
		for j in 10:
			var u := j / 9.0
			var mid := foot + UP * (height * u + 0.097) + side * (0.121 * sin(t * 2.3 + i * 0.36 + u * 5.0))
			cube(out, mid, 0.092 if j % 3 else 0.117, SAP[2 if j % 3 else 1])
		cube(out, foot + UP * (height + 0.142), 0.088, PEARL, 0.72)
	if c.plant.is_finite():
		var rise := smoothstep(0.0, float(c.cfg.bud_s), t - float(c.root_at))
		for j in 16:
			var u := (j + 0.5) / 16.0
			var level: Vector3 = c.plant + UP * (float(c.cfg.pod_h) * rise * u + 0.043)
			var width := float(c.cfg.pod_r) * (0.53 + 0.47 * sin(u * PI))
			for i in 16:
				var axis := Vector3.RIGHT.rotated(UP, TAU * i / 16.0 + u)
				cube(out, level + axis * width, 0.169, SAP[2] if i % 4 == 0 else ICE[1 + (j + i) % 3], 0.28)
				if j % 4 == 0 and i % 4 == 0:
					cube(out, level + axis * (width + 0.088) + UP * 0.094, 0.111, PEARL, 0.51)


static func _shins(out: Array, q: Dictionary, t: float, one: bool) -> void:
	var growth := smoothstep(0.0, 0.16, t - float(q.born))
	for p: VoxelPart in q.limbs:
		if not is_instance_valid(p) or p.missing or p.severed:
			continue
		var axes := p.global_transform.orthonormalized()
		var radius := maxf(p.half_ext.x, p.half_ext.z) + (0.071 if one else 0.052)
		for i in 30:
			var u := i / 29.0
			if u > growth:
				break
			var a := u * TAU * (1.0 if one else 1.65)
			var axis := Vector3(cos(a), 0, sin(a))
			var h := p.half_ext.y * (-0.51 if one else u * 1.75 - 0.87)
			var at := axes * (axis * radius + UP * h)
			cube(out, at, 0.068 if one else 0.063, SAP[2] if t - float(q.born) < u * 0.35 else ICE[2 + i % 2], 0.45)
			if one:
				if i % 3 == 0:
					cube(out, at + axes.basis * (axis * 0.045 + UP * 0.045), 0.052, MINT, 0.47)
			else:
				var tip := axes * (-axis * radius + UP * h)
				cube(out, tip, 0.081, SAP[1 if i % 3 else 3], 0.21)
				if i % 5 == 0:
					cube(out, tip + UP * 0.071, 0.075, ICE[3], 0.73)


static func common(c: Node, out: Array, shell: bool) -> void:
	var t := float(c.age)
	if shell:
		_spindles(c, out, t)
	for q: Dictionary in c.knots.values():
		_shins(out, q, t, not shell)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) * 10.0), 2, 164)
		var axis := a.direction_to(b)
		var side := axis.cross(UP if absf(axis.y) < 0.98 else Vector3.RIGHT).normalized()
		for i in range(2, n + 1):
			var u := float(i) / n
			var mid := a.lerp(b, u)
			var twist := side.rotated(axis, u * n * 0.36 - t * 8.6) * 0.084 if not axis.is_zero_approx() else Vector3.ZERO
			cube(out, mid + twist, 0.097, ICE[2 + i % 2] if shell else SAP[1 + i % 3], 0.32)
			cube(out, mid - twist, 0.081, MINT if shell else ICE[2], 0.29)
			if i % 4 == 0:
				cube(out, mid + twist * 1.82, 0.072, PEARL, 0.67)
	if not c.fan.is_empty():
		var u := clampf((t - float(c.fan.born)) / 0.48, 0.0, 1.0)
		for j in 23:
			var a := lerpf(-1.02, 1.02, j / 22.0) if c.fan.fan else TAU * j / 23.0
			var axis: Vector3 = c.flat_aim().rotated(UP, a)
			var high := 0.36 * sin(u * PI) + 0.16 * sin(j * 1.34)
			var mid: Vector3 = c.fan.at + axis * float(c.fan.r) * u + UP * high
			for k in 4:
				var bend := axis.cross(UP) * sin(k * 0.57 + t * 5.7) * 0.065
				cube(out, mid - axis * k * 0.08 + bend, (0.12 - 0.019 * k) * (1.0 - u * u), ICE[3 - k] if shell else SAP[3 - k], 0.39)
	if not c.trap.is_empty():
		for i in 3 if shell else 5:
			var axis := Vector3.RIGHT.rotated(UP, i * TAU / (3.0 if shell else 5.0))
			for j in 5:
				var tip: Vector3 = c.trap.at + axis * (0.081 * j) + UP * (0.055 + 0.029 * sin(t * 3.0 + i))
				cube(out, tip, 0.106 - j * 0.014, ICE[1 + j % 3] if shell else SAP[1 + j % 3], 0.32)
