extends RefCounted
## The needle is a single white seam. Violet index and thumb hold a
## square of gold foil. A thread to the real tip shows resisted motion.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const UP := Vector3.UP
const CORE := Color("fffbe0")
const AMBER := Color("ffbc4e")
const IRIS := Color("b96ef8")
const INK := Color("441659")


static func print_style() -> Dictionary:
	return {"kind": "plaster", "colors": [INK, Hand.DEEP, IRIS], "cold": [AMBER, CORE], "emit": 0.29,
		"size": 0.052, "fill": 0.115, "climb_s": 0.17, "burn_s": 0.29, "linger_s": 0.46,
		"top": 0.86, "run_m": 0.14, "sheen": 0.59}


static func _thread(out: Array, a: Vector3, b: Vector3, dim: bool, size: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / maxf(0.037, size)), 1, 228)
	for j in n:
		var at := a.lerp(b, float(j) / n)
		var color := (Hand.RIM if j % 3 else IRIS) if dim else (CORE if j % 8 else AMBER)
		out.append(VoxelShape.cube(at, size, color, 0.49 if dim else 0.98))


static func _pin(out: Array, at: Vector3, way: Vector3, size: float, k: float) -> void:
	var right := way.cross(UP)
	Hand.far_cubes(out, Hand.facing(at - way * 0.108 * size, way), 0.39 * size, 0.62)
	for i: int in [-1, 1]:
		for j in 5:
			var y := (0.06 + k * 0.012) * (4 - j)
			var r := 0.048 * j
			for side: int in [-1, 1]:
				var p := at + (UP * i * y + right * r * side + way * 0.042) * size
				var c := AMBER if j == 4 else (CORE if j == 0 else Hand.RIM)
				out.append(VoxelShape.cube(p, 0.066 * size, c, 0.64))
	out.append(VoxelShape.cube(at, 0.109 * size, CORE, 0.93))


static func _lace(out: Array, at: Vector3, axis: Vector3, width: float, k: float, spread: float) -> void:
	for j in range(-4, 5):
		var dx := width * j / 4.0
		var dy := 0.125 * (4 - absi(j)) * spread
		var base := at + axis * dx
		for i: int in [-1, 1]:
			out.append(VoxelShape.cube(base + UP * dy * i, 0.107, IRIS if j % 2 else Hand.DEEP, 0.37))
			out.append(VoxelShape.cube(base + UP * (dy + 0.069 + 0.05 * k) * i, 0.048, AMBER, 0.74))
		if j % 2 == 0:
			for n in 5:
				var point := base + UP * (n - 2) * 0.382 * spread
				out.append(VoxelShape.cube(point, 0.051, CORE, 0.49))


static func _sigil(out: Array, at: Vector3, way: Vector3) -> void:
	var side := way.cross(UP)
	for mirror: int in [-1, 1]:
		for j in 13:
			var step := absi(j - 6)
			var r := 0.125 * (step + 1) * mirror
			var p := at + side * (j - 6) * 0.149 + way * r + UP * 0.064
			var c := IRIS if j % 3 else AMBER
			out.append(VoxelShape.cube(p, 0.158, c, 0.48))
			out.append(VoxelShape.cube(p + way * mirror * 0.116, 0.085, INK, 0.12))
		for j in 6:
			out.append(VoxelShape.cube(at + way * mirror * (0.37 + 0.13 * j) + UP * 0.064, 0.108, CORE, 0.76))


static func paint(c: Node, out: Array) -> void:
	var calm := is_instance_valid(c.court.hud) and bool(c.court.hud.reduce_motion)
	var pulse := 0.5 if calm else 0.5 + 0.5 * sin(5.72 * float(c.age))
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	for e: Dictionary in c.lines:
		var u := clampf(float(e.end - c.age) / float(c.cfg.trace_s), 0.21, 1.0)
		_thread(out, e.a, e.b, e.dim, 0.046 + 0.035 * u)
	for q in c.pins:
		if q.falling:
			continue
		_pin(out, q.at, way, 1.23, pulse)
		if is_instance_valid(q.wand) and q.loose.is_empty():
			_thread(out, q.at, q.wand.tip_world(), true, 0.049)
		for e: Dictionary in q.trims:
			_pin(out, e.at, way, 0.58, pulse)
	if c.spec.form == "raise":
		for p: Vector3 in c.anchors:
			_pin(out, p + UP * pulse * 0.064, way, 1.59, pulse)
			for i in 9:
				var r := 0.18 * (1.0 - float(i) / 9.0)
				var axis := side.rotated(UP, i * 0.75)
				out.append(VoxelShape.cube(p + axis * r - UP * (0.32 + i * 0.094), 0.078, AMBER if i % 2 else Hand.RIM, 0.42))
	else:
		# The warning is a narrow bright seam. Only a fully open eye
		# can catch the wand. Keep its centre fixed for reduced motion.
		var spread := lerpf(0.18, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
		for p: Vector3 in c.anchors:
			_lace(out, p, side, 0.46, pulse, spread)
	if not c.trap.is_empty():
		_sigil(out, c.trap.at, way)
		_pin(out, c.trap.at + UP * 0.25, way, 0.81, pulse)
	if not c.guard.is_empty() and is_instance_valid(c.guard.weapon):
		var tip: Vector3 = c.guard.weapon.tip_world()
		var handle: Vector3 = c.guard.weapon.global_position
		_thread(out, tip, handle, true, 0.048)
		_pin(out, handle, way, 0.61, pulse)
