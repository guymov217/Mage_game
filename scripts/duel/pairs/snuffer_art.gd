extends RefCounted
## Blackened copper candle snuffers close over a stolen flame. The last
## ember draws up into the hood. Long silver streamers show the draft.
const UP := Vector3.UP
const COAL := [Color("170f23"), Color("352742"), Color("544562"), Color("827598")]
const SILVER := Color("d7ebef")
const BRASS := Color("c9926b")
const LAST := Color("f6c882")


static func ash() -> Dictionary:
	return {"kind": "plaster", "colors": COAL, "cold": [COAL[2], COAL[1]], "emit": 0.0,
		"size": 0.062, "fill": 0.105, "climb_s": 0.21, "burn_s": 0.39, "linger_s": 0.75,
		"top": 0.91, "run_m": 0.19, "sheen": 0.38}


static func wisp(t: float, speed: float, look: Dictionary) -> Array:
	var out := []
	# Three hooked vanes twist back from a soot-black nose.
	for i in 3:
		for j in 18:
			var u := j / 17.0
			var a := i * TAU / 3.0 + t * 6.1 - u * 3.1
			var wing := Vector3(cos(a), sin(a), 0)
			var span := (0.37 + 0.057 * cos(t * 9.0)) * sin(PI * pow(u, 0.7))
			var at := wing * span + Vector3.BACK * (u * minf(speed * t + 0.35, 1.26) - 0.23)
			var r := 0.128 - 0.061 * u
			out.append(VoxelShape.cube(at, r, SILVER if look.bright else COAL[i], 0.0))
			if j < 13:
				out.append(VoxelShape.cube(at - wing * 0.097, r, COAL[0], 0.0))
			if look.haze or look.bright:
				var edge := at + wing * (0.1 + 0.061 * sin(9.0 * u - 11.0 * t))
				out.append(VoxelShape.cube(edge, 0.073, SILVER, 0.0, 0.55))
	return out


static func _hood(out: Array, at: Vector3, scale_: float, fall: float, tilt: Vector3) -> void:
	# A flared mouth, three stepped courses of dark brass, riveted
	# lower lip and the narrow spike of the handle above the cap.
	for tier in 4:
		var r := float([0.30, 0.225, 0.178, 0.113][tier])
		var n := 14 - tier * 2
		var centre := at + UP * (0.119 * tier * scale_) + tilt * (0.07 * tier * scale_)
		for j in n:
			var a := j * TAU / n + tier * 0.17
			var p := centre + Vector3(cos(a), 0, sin(a)) * r * scale_
			var tint: Color = BRASS if tier == 0 and j % 2 == 0 else COAL[(j + tier) % 3]
			out.append(VoxelShape.cube(p, 0.153 * scale_, tint, 0.0, 1.0, 0.57))
	for j in 3:
		var h := (0.49 + 0.106 * j) * scale_
		out.append(VoxelShape.cube(at + (UP + tilt * 0.51) * h, 0.117 * scale_, BRASS if j == 2 else COAL[1], 0.0))
	# The ember rises into the cap while the cap dips, then vanishes.
	for i in 7:
		var u := i / 7.0
		var p := at - UP * (u * 0.35 + (1.0 - fall) * 0.7) * scale_
		p += tilt * (sin(u * PI) * 0.25 * scale_)
		var tint := LAST.lerp(COAL[2], fall)
		if fall < 1.0:
			out.append(VoxelShape.cube(p, (1.0 - fall) * 0.116 * scale_, tint, 0.0))


static func _draw_in(out: Array, at: Vector3, r: float, t: float, phase: float, fade: float, lift: float) -> void:
	# A torn ribbon that runs from the edge toward the dead wick.
	for j in 15:
		var u := j / 14.0
		var a := phase + u * 1.53 + t * 0.58
		var radius := r * (1.0 - u * 0.93)
		var v := 0.21 * sin(u * 5.1 + t * 3.7 + phase)
		var p := at + Vector3(cos(a), 0, sin(a)) * radius + UP * (v + lift * (u - 0.46))
		var glint := fposmod(u - t * 1.4 + phase, 1.0)
		var w := clampf(0.055 * r, 0.07, 0.148) * fade
		out.append(VoxelShape.cube(p, w, COAL[2] if glint > 0.19 else SILVER, 0.0, 0.8))
		if j % 3 != 1:
			out.append(VoxelShape.cube(p - UP * w, w * 1.14, COAL[0], 0.0, 0.74))

static func _pocket(c: Node, out: Array, e: Dictionary) -> void:
	var t := float(c.age - e.born)
	var fall := smoothstep(0.0, float(c.cfg.arm_s if c.spec.form == "wall" else c.cfg.whorl_s), t)
	var fade := clampf(float(e.end - c.age) * 3.7, 0.0, 1.0)
	if fade <= 0.01:
		return
	var at: Vector3 = e.at
	var r := float(e.r)
	var curtain: bool = c.spec.form == "wall"
	var jet: bool = c.spec.form == "beam"
	var lift := 2.87 if c.spec.form == "raise" else (1.52 if curtain else 0.93)
	var phase := float(e.serial) * 1.842
	var bells := 1 if curtain or jet else 3
	var reach := 0.0 if bells == 1 else r * 0.63
	for k in bells:
		var a := phase + TAU * k / bells - 0.14 * fall
		var side := Vector3(cos(a), 0, sin(a))
		var sway := sin(t * 3.2 + phase + k)
		var high := lift * 0.43 + 0.143 * sway + (1.0 - fall) * 0.36
		if curtain:
			high += 0.35 if int(e.serial) % 2 == 0 else -0.29
		var cap := at + side * reach + UP * high
		var size := 0.65 if jet else (1.06 if curtain else 0.81)
		_hood(out, cap, size * fade, fall, side * sway * 0.52)
		# A falling thread of cooled ash marks the safe way out.
		for i in 8:
			var u := fposmod(t * 0.85 + i / 8.0, 1.0)
			var p := cap - UP * ((high + 0.81) * u)
			p += side * (0.069 * cos(t * 7.0 + u * 4.3) + 0.23 * u * u)
			out.append(VoxelShape.cube(p, (0.13 - u * 0.065) * fade, COAL[i % 4], 0.0))
	for i in (2 if curtain or jet else 5):
		_draw_in(out, at, r, t, phase + i * 2.09, fade, lift)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for e: Dictionary in c.pockets:
		_pocket(c, out, e)
	if not c.trap.is_empty():
		var root: Vector3 = c.trap.at + UP * 0.07
		var ready := t >= float(c.trap.arm)
		for i in 3:
			var a := TAU * i / 3.0
			_draw_in(out, root + UP * 0.18, float(c.trap.r), t, a, 0.93, 0.04)
			var tip := root + Vector3(cos(a), 0, sin(a)) * float(c.trap.r)
			_hood(out, tip + UP * (0.19 if ready else 0.32), 0.57, 1.0, Vector3.ZERO)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var here: Vector3 = c.source.torso.global_position
		for i in 3:
			_draw_in(out, here, 0.81, t, i * TAU / 3.0, minf(1.0, c.coat * 4.0), 1.15)
	if not c.jet.is_empty():
		var head: Vector3 = c.jet.from
		var end: Vector3 = c.jet.to
		var side := head.direction_to(end).cross(UP).normalized()
		var n := clampi(ceili(head.distance_to(end) * 8.0), 3, 128)
		for i in n:
			var u := i / float(n)
			var a := t * 8.3 - u * 13.0
			var at := head.lerp(end, u)
			var r := 0.067 + 0.15 * u
			var offset := (UP * sin(a) + side * cos(a)) * r
			out.append(VoxelShape.cube(at + offset, 0.153, COAL[0], 0.0))
			out.append(VoxelShape.cube(at - offset, 0.105, SILVER if i % 6 < 3 else COAL[2], 0.0))
