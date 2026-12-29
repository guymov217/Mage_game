extends RefCounted
## Open ribs, elbow and knee joints. One figure is made of suspended water
## and the other of salt-stained bone, with water running between the ribs.
const UP := Vector3.UP
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const SEA := [Color("104760"), Color("147d86"), Color("41babe"), Color("8ee2dd")]
const GLASS := Color("dffdf3")
const DEEP := Color("142f49")
const SALT := [Color("655a4c"), Color("a38d70"), Color("d5cba5"), Color("f1e5c6")]


static func foam() -> Dictionary:
	return {"kind": "plaster", "colors": SEA, "cold": [SEA[1], SEA[0]], "emit": 0.11,
		"size": 0.058, "fill": 0.114, "climb_s": 0.21, "burn_s": 0.41, "linger_s": 0.62,
		"top": 0.98, "run_m": 0.16, "sheen": 0.72}


static func jet(t: float, _speed: float) -> Array:
	var out := []
	for i in 18:
		var a := i * 0.38 + t * 3.5
		var r := 0.194 - i * 0.008
		var centre := Vector3.BACK * (i * 0.077 - 0.35)
		for j in 3:
			var q := a + TAU * j / 3.0
			var at := centre + Vector3(cos(q), sin(q), 0) * r
			out.append(VoxelShape.cube(at, r * 0.79, GLASS if i == 0 else SEA[j + 1], 0.17, 0.91, 0.87))
	return out


static func rod(out: Array, a: Vector3, b: Vector3, r: float, col: Color, emit: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / maxf(r * 0.78, 0.02)), 2, 16)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, float(i) / n), r, col, emit, 0.96, 0.65))


static func _walker(c: Node, out: Array, solid: bool, t: float) -> void:
	var foot: Vector3 = c.body.global_position
	var dir: Vector3 = c.facing
	var side := dir.cross(UP)
	var frozen: bool = c.frozen_to > c.age
	var k := maxf(0.07, smoothstep(0.0, float(c.cfg.rise_s), float(c.age - c.born)))
	var stretch: float = c.reach
	var skin: Array = SALT if solid and not frozen else SEA
	var em := 0.03 if solid else 0.23
	var phase: float = c.stride * 6.68
	var ribs := foot + UP * (1.16 + 0.039 * cos(phase * 2.0)) * k + dir * stretch * 0.24
	var head := ribs + UP * 0.488 * k + dir * (0.095 + stretch * 0.14) * k
	var hip := foot + UP * 0.78 * k
	var captive: bool = c.attached()
	if captive:
		# The rib cage folds around the neck and becomes a ventilated hood.
		ribs = foot + UP * 1.48
		head = ribs + UP * 0.23
		hip = ribs - UP * 0.27
		stretch = 1.0
	if not solid and c.ripple > c.age:
		head += side * 0.084
	rod(out, hip, ribs + UP * 0.24 * k, 0.114 * k, skin[1], em)
	for sign_: float in [-1.0, 1.0]:
		var right := side * sign_
		for j in 4:
			var arc := ribs + UP * (0.189 - j * 0.111) * k
			var spread := (0.287 - 0.021 * j) * k
			for i in 9:
				var angle := i * PI / 8.9
				var p := arc + right * sin(angle) * spread - dir * cos(angle) * 0.185 * k - UP * 0.064 * sin(angle) * k
				out.append(VoxelShape.cube(p, 0.088 * k, skin[3 if i < 5 else 2], em, 0.96, 0.82))
		var shoulder := ribs + right * 0.32 * k + UP * 0.197 * k
		var swing := sign_ * sin(phase)
		var elbow := shoulder + k * (right * 0.09 - UP * (0.31 - stretch * 0.18) + dir * (0.39 * stretch - 0.113 * swing))
		var wrist := elbow + dir * (0.33 - 0.127 * swing) * k + UP * (0.21 * stretch - 0.106) * k
		if sign_>0.0 and stretch>0.0 and not captive and is_instance_valid(c.hand) and c.hand.palm.is_finite():
			wrist = c.hand.palm
			elbow = shoulder.lerp(wrist,0.52) + right*0.10 - UP*0.07
		if captive:
			wrist = head + dir * 0.32 + right * 0.1
			elbow = head + right * 0.42 - UP * 0.074
		rod(out, shoulder, elbow, 0.115 * k, skin[2], em)
		rod(out, elbow, wrist, 0.094 * k, skin[3], em)
		for j in 3:
			var digit := wrist + right * (j - 1) * 0.068 * k
			rod(out, digit, digit + (dir * 0.14 - UP * 0.096) * k, 0.058 * k, skin[2], em)
		if not captive:
			var upper := hip + right * 0.134 * k
			var knee := upper + dir * (0.137 + swing * 0.132) * k - UP * 0.36 * k
			var heel := foot + right * 0.19 * k + dir * swing * 0.268 * k + UP * (0.09 + 0.094 * maxf(0.0, cos(phase) * sign_)) * k
			rod(out, upper, knee, 0.14 * k, skin[2], em)
			rod(out, knee, heel, 0.11 * k, skin[3], em)
			rod(out, heel, heel + dir * 0.21 * k, 0.123 * k, skin[2], em)
	if solid and not frozen:
		Skull.draw(out, head, dir, k * 0.86, 0.83, stretch, SEA[3])
	else:
		# A translucent water double keeps the same tidal palette as its ribs.
		for x: float in [-1.0, 1.0]:
			var right := side * x
			var temple := head + right * 0.091 * k
			out.append(VoxelShape.cube(temple, 0.242 * k, skin[2], em))
			out.append(VoxelShape.cube(temple + dir * 0.136 * k, 0.106 * k, DEEP, 0.0))
			out.append(VoxelShape.cube(temple + dir * 0.197 * k, 0.047 * k, GLASS, 0.52))
			for j in 3:
				var pos := head + k * (-UP * (0.115 + 0.018 * j + 0.059 * stretch) + right * (0.024 + j * 0.049) + dir * 0.115)
				out.append(VoxelShape.cube(pos, 0.061 * k, skin[3], em))
	if not solid or frozen:
		for j in 23:
			var angle := j * 2.4 + t * 1.81
			var cap := fposmod(j * 0.314 + t * 0.42, 1.0)
			var radial := dir * sin(angle) + side * cos(angle)
			var p := ribs + radial * (0.34 + cap * 0.073) + UP * (cap - 0.37) * 1.24
			out.append(VoxelShape.cube(p, 0.05 + 0.022 * sin(angle), GLASS, 0.16, 0.87, 0.75))
	if frozen:
		for i in 8:
			var axis := dir.rotated(UP, PI * i * 0.25)
			rod(out, foot + axis * 0.37, ribs + axis * 0.27 + UP * (0.16 + i * 0.064), 0.144, GLASS, 0.18)


static func _wall(c: Node, out: Array, foot: Vector3, i: int, t: float) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var rise := lerpf(0.33, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
	for j in 14:
		var height := 1.27 + 0.67 * sin(PI * j / 13.0) + 0.207 * sin(t + i * 1.6)
		height *= rise
		var base := foot + side * (j * 0.068 - 0.442)
		for lane in 3:
			var u := fposmod(float(lane) / 3.0 + t * 0.31 + j * 0.023, 1.0)
			var at: Vector3 = base + UP * u * height + c.flat_aim() * 0.26 * u * u
			out.append(VoxelShape.cube(at, 0.113, SEA[(j + lane) % 3], 0.08, 0.93, 0.71))
		out.append(VoxelShape.cube(base + UP * height + c.flat_aim() * 0.26, 0.13, GLASS, 0.17))


static func quiet(c: Node) -> bool:
	return is_instance_valid(c.court.hud) and c.court.hud.reduce_motion


static func paint(c: Node, out: Array, solid: bool) -> void:
	var t: float = 0.0 if quiet(c) else c.age
	if is_instance_valid(c.body):
		_walker(c, out, solid, 0.0 if c.frozen_to > c.age else t)
	if not solid:
		for i in c.lines.size():
			_wall(c, out, c.lines[i], i, t)
	if not c.jet.is_empty():
		var jet_: Dictionary = c.jet
		var n := clampi(ceili(jet_.from.distance_to(jet_.to) * 8.0), 8, 132)
		for i in n:
			var u := float(i) / n
			var at: Vector3 = jet_.from.lerp(jet_.to, u)
			var side: Vector3 = jet_.dir.cross(UP).rotated(jet_.dir, 21.0 * u + t * 5.14)
			out.append(VoxelShape.cube(at + side * 0.071, 0.123, SEA[i % 4], 0.15))
			out.append(VoxelShape.cube(at - side * 0.083, 0.068, SALT[2] if solid else GLASS, 0.12))
	if not c.trap.is_empty():
		for n in 3:
			var axis := Vector3.FORWARD.rotated(UP, n * TAU / 3.0)
			for i in 15:
				var u := i / 14.0
				var p: Vector3 = c.trap.at + axis.rotated(UP, 1.13 * u) * (0.13 + 0.86 * u)
				p += UP * (0.052 + 0.047 * sin(PI * u))
				out.append(VoxelShape.cube(p, 0.128, SALT[2] if solid and i % 2 == 0 else SEA[i % 4], 0.13))
	if c.coat > 0.0:
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				for i in 8:
					var lip := p.to_global(Vector3(0.084, p.half_ext.y * (i / 3.5 - 1.0), 0.055))
					out.append(VoxelShape.cube(lip, 0.12, SALT[2] if solid and i % 2 == 0 else SEA[i % 4], 0.17))
	for w: Dictionary in c.waves:
		var u := clampf(float(c.age - w.born) / 0.49, 0.0, 1.0)
		var arc := deg_to_rad(float(c.cfg.fan_deg)) if c.spec.form == "burst" else PI
		for j in 17:
			var dir: Vector3 = c.flat_aim().rotated(UP, arc * (j / 8.5 - 1.0))
			for i in 6:
				var v := u - 0.041 * i
				var crest := sin(PI * maxf(0.0, v)) * (0.47 + 0.175 * sin(j * 2.1))
				var p: Vector3 = w.at + dir * float(w.r) * maxf(0.0, v) + UP * crest
				out.append(VoxelShape.cube(p, 0.175 - i * 0.015, GLASS if i == 0 else SEA[i % 3], 0.13))
