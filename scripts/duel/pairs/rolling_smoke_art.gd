extends RefCounted
## A breaking wave turns around a horizontal axle. Wind combs the upper
## edge over the dark body, then whitecaps hook down and back underneath.
## Work in the measured local frame, including after a rival turns it.
const UP := Vector3.UP
const INK := [Color("19142d"), Color("281c44"), Color("422965"), Color("7048a5")]
const LIP := Color("b996fb")
const AIR := Color("dffbf7")
const JADE := Color("85e3dc")


static func dust() -> Dictionary:
	return {"kind": "plaster", "colors": [INK[2], LIP, AIR], "cold": [INK[0], JADE], "size": 0.069,
		"fill": 0.14, "emit": 0.31, "climb_s": 0.19, "burn_s": 0.22, "linger_s": 0.58, "top": 0.88}


static func _breaker(c: Node, out: Array, e: Dictionary, thin: bool, calm: bool) -> void:
	var at: Vector3 = e.at
	var d: Vector3 = e.dir
	var wing := d.cross(UP)
	var t := float(c.age)
	var phase := float(e.phase) * 2.4
	var h := float(c.height(e))
	var r := float(c.radius(e))
	var w := float(e.half)
	var end := clampf((float(e.ends) - t) / float(c.cfg.fade_s), 0.0, 1.0)
	if end <= 0.025:
		return
	var fraction := 0.36 if calm else 1.0
	var roll := (float(e.track) / r + (t - float(e.born)) * 1.46) * fraction
	var n := 3 if thin else clampi(ceili(w * 5.7), 4, 9)
	var pitch := w * 2.0 / n
	var mouth := (float(e.release) - t) / maxf(0.01, float(e.release) - float(e.born))
	var rise := maxf(0.0, mouth) if c.spec.form == "raise" else 0.0
	var whirl := maxf(0.0, mouth) if c.spec.form == "burst" else 0.0
	var split := 1.0 - end
	for i in n:
		var u := (i + 0.5) * (2.0 / n) - 1.0
		var arch := sqrt(maxf(0.0, 1.0 - u * u))
		var key := phase + u * 3.2
		var a := roll + key
		var axis := d.rotated(UP, whirl * (u * 2.3 + t * 2.1 * fraction))
		var root := at + wing * (u * w + signf(u) * split * 0.29)
		var high := h * (0.62 + 0.33 * arch + 0.058 * sin(a + i))
		var depth := r * (0.25 + 0.67 * arch)
		var sz := minf(0.53, pitch * 1.28) * end
		var spine := root + UP * (high * 0.15) + axis * (depth * 0.28)
		var sweep := root + UP * (high * 0.56) + axis * (depth * 0.19)
		# The centre line breathes through the folds. The crest leans
		# out; a newly raised one starts as a tall, tightly wound flue.
		for j in 5:
			var bend := -1.23 + 0.64 * j + 0.17 * sin(a)
			var tint: Color = INK[clampi(j - 1 + ((i + j) % 2), 0, 3)]
			var p := sweep + UP * high * 0.37 * cos(bend) + axis * depth * 0.7 * sin(bend)
			p += wing * (0.061 * sin(key + roll + j))
			if rise > 0.0:
				var funnel := at + UP * (high * (0.16 + j * 0.18))
				funnel += axis.rotated(UP, key + j * 0.81 + t * 4.0 * fraction) * (w * (0.15 + j * 0.105))
				p = p.lerp(funnel, rise)
			var size := sz * (0.95 + 0.14 * sin(a + j * 1.28))
			if e.lit:
				tint = tint.lerp(AIR, split)
			out.append(VoxelShape.cube(p, size, tint, 0.08))
			if j == 3:
				var foam := p + UP * (size * 0.51)
				out.append(VoxelShape.cube(foam, size * 0.32, LIP, 0.67))
		out.append(VoxelShape.cube(spine, sz * 0.99, INK[0], 0.0))
		out.append(VoxelShape.cube(spine - axis * depth * 0.62 + UP * sz * 0.41, sz * 0.81, INK[1], 0.0))
		if not thin or i == 1:
			# A moving stitch runs over the roll and under the lip.
			for j in (5 if thin else 8):
				var k := fposmod(0.21 * roll + j * 0.077 + u * 0.19, 1.0)
				var phi := lerpf(-1.73, 2.75, k)
				var rim := sweep + axis * depth * 1.05 * sin(phi) + UP * high * 0.48 * cos(phi)
				out.append(VoxelShape.cube(rim, (0.055 + k * 0.044) * end, AIR if j % 3 else JADE, 1.14))
	# A downwind pennant with a bright leading point and a broken tail.
	for i in (1 if thin else 3):
		var f := fposmod(roll * 0.31 + i * 0.39, 1.0)
		var brow := at + wing * w * sin(phase + i * 2.4) * 0.69
		var lead := brow + UP * (h * (0.24 + 0.17 * i)) + d * r * (1.14 * f - 0.42)
		for j in 7:
			var p := lead - d * j * 0.126 + UP * (0.078 * sin(j * 0.61 + f * 2.0))
			out.append(VoxelShape.cube(p, (0.112 - j * 0.01) * end, AIR if j < 2 else LIP, 0.85))


static func _wait(c: Node, out: Array, t: float) -> void:
	# Interlocking feather vanes on the floor, all pointing downwind.
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for k in 3:
		var tip: Vector3 = c.trap.at + d * (0.52 - 0.38 * k) + UP * 0.072
		for sign_: float in [-1.0, 1.0]:
			for j in 6:
				var p := tip + (side * sign_ - d * 0.59) * (j * 0.105)
				out.append(VoxelShape.cube(p, 0.142, INK[2], 0.08))
				out.append(VoxelShape.cube(p + UP * 0.076, 0.066, AIR if k == 0 else LIP, 0.58 + 0.31 * sin(t * 3.0 - j * 0.61 - k)))


static func _pressure(c: Node, out: Array, g: Dictionary, t: float) -> void:
	var o: Vector3 = g.from
	var far := float(c.wind.head(g))
	if far < 0.2:
		return
	# A few white feathers make the radial impact readable even before
	# the Burst starts to move. A lofted shot has the same trim in air.
	var d: Vector3 = g.dir
	var fade := 1.0 - smoothstep(0.0, float(g.blow), float(g.t) - float(g.far) / float(c.cfg.front_mps))
	if g.ring:
		for i in 10:
			var ray := d.rotated(UP, TAU * i / 10.0)
			var p := o + ray * far
			for j in 4:
				var q := p - ray * j * 0.131 + ray.cross(UP) * 0.062 * j + UP * 0.08 * sin(t * 7.0 + i + j)
				out.append(VoxelShape.cube(q, fade * (0.11 - j * 0.011), AIR if j == 0 else JADE, 0.91))
	elif c.spec.form != "beam" and c.sees(o, o + d * far):
		var side := d.cross(UP).normalized()
		if side.is_zero_approx():
			side = Vector3.RIGHT
		var high := side.cross(d)
		for i in 3:
			for j in 9:
				var a := TAU * i / 3.0 + t * 4.6 - j * 0.29
				var q := o + d * maxf(0.0, far - j * 0.12) + (high * sin(a) + side * cos(a)) * (0.09 + 0.037 * j)
				out.append(VoxelShape.cube(q, fade * (0.129 - j * 0.009), AIR if j < 2 else LIP, 0.99))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var t := float(c.age) * (0.36 if calm else 1.0)
	for g: Dictionary in c.wind.gusts:
		_pressure(c, out, g, t)
	var thin: bool = c.banks.size() >= 5
	for e: Dictionary in c.banks:
		_breaker(c, out, e, thin, calm)
	if not c.trap.is_empty():
		_wait(c, out, t)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var wing := a.direction_to(b).cross(UP).normalized()
		for i in 48:
			var u := fposmod(i / 48.0 + t * 1.78, 1.0)
			var p := a.lerp(b, u) + wing * 0.071 * sin(u * 34.0 + t * 3.0)
			out.append(VoxelShape.cube(p, 0.159, INK[1], 0.0))
			out.append(VoxelShape.cube(p + UP * 0.092, 0.072, AIR if i % 6 == 0 else LIP, 0.94))
	if c.coat > 0.0 and is_instance_valid(c.source):
		var f: Fighter = c.source
		var d := -f.torso.linear_velocity.slide(UP).normalized()
		if d.is_zero_approx():
			d = -c.flat_aim()
		var flank := d.cross(UP)
		for sign_: float in [-1.0, 1.0]:
			for i in 13:
				var u := i / 12.0
				var p := f.torso.global_position + UP * (0.31 - 0.83 * u + 0.07 * sin(t * 5.0 - u * 6.0))
				p += flank * sign_ * (0.19 + u * 0.14) + d * (0.22 + u * u * 0.84)
				out.append(VoxelShape.cube(p, 0.159 - 0.069 * u, INK[i % 3], 0.04))
				out.append(VoxelShape.cube(p + flank * sign_ * 0.095, 0.063, AIR if i % 4 else LIP, 0.8))
