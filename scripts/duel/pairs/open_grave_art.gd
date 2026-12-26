extends RefCounted
## Broken burial slabs lift from the seams. The long side points at the
## exit, where the bones reach upwards instead of curling down.
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP
const ASH := Color("405456")
const INK := Color("0b202e")
const TEAL := Color("35f5d4")
const EMERALD := Color("7dff9a")
const MILK := Color("d9ffca")
const BONES := [Hands.BONE, Hands.IVORY, Hands.JOINT]


static func handprint() -> Dictionary:
	return {"kind": "plaster", "colors": [TEAL, Hands.IVORY, ASH], "cold": [TEAL, ASH], "emit": 0.34,
		"size": 0.048, "fill": 0.15, "climb_s": 0.15, "burn_s": 0.16, "linger_s": 0.51, "top": 0.51, "run_m": 0.25}


static func spear(t: float, speed: float) -> Array:
	var out := []
	var roll := t * 6.7
	for j in 17:
		var p := Vector3.BACK * (j * 0.061 - 0.27)
		out.append(VoxelShape.cube(p, 0.056 + 0.016 * mini(4, j), Hands.IVORY if j < 5 else Hands.BONE, 0.0))
		if j in [3, 4, 5, 11, 12]:
			for side in [-1.0, 1.0]:
				var fin := Vector3((j % 8) * 0.035 * float(side), 0, 0).rotated(Vector3.BACK, roll)
				out.append(VoxelShape.cube(p + fin, 0.101, Hands.IVORY, 0.0))
		if j > 3:
			var off := Vector3(0.076, 0, 0.0).rotated(Vector3.BACK, roll + j * 0.54)
			out.append(VoxelShape.cube(p + off, 0.059, TEAL, 0.68))
	for i in 16:
		var u := i / 16.0
		var p := Vector3(cos(roll + i) * 0.09, sin(roll + i) * 0.09, 0.65 + u * minf(speed * t, 1.0))
		out.append(VoxelShape.cube(p, 0.068 - 0.046 * u, EMERALD, 0.48))
	return out


static func _crack(out: Array, a: Vector3, b: Vector3, t: float) -> void:
	var steps := clampi(ceili(a.distance_to(b) / 0.11), 3, 96)
	var side := a.direction_to(b).cross(UP)
	for i in steps:
		var u := i / float(steps)
		var p := a.lerp(b, u) + side * (0.041 * sin(t * 7.0 + 1.16 * i))
		out.append(VoxelShape.cube(p, 0.116, INK, 0.0))
		out.append(VoxelShape.cube(p + UP * 0.052, 0.058, TEAL if i % 3 == 0 else EMERALD, 0.73))


static func _slabs(out: Array, at: Vector3, forward: Vector3, r: float, t: float, closure: float, outwards: bool) -> void:
	var side := forward.cross(UP)
	var rim := TEAL if outwards else EMERALD
	# A sunken coffin with bevelled corners. Its broken cap slides
	# apart in opposing directions, exposing an inner seam of light.
	for i in range(-4, 5):
		var length := 0.89 - maxf(0.0, absi(i) - 1.0) * 0.146
		var step := 0.202 * r
		var row := at + forward * step * i
		for j in range(-4, 5):
			if absf(j * 0.21) >= length:
				continue
			var p := row + side * step * j
			p.y -= step * 0.41
			out.append(VoxelShape.cube(p, step * 1.02, INK, 0.0, 0.08))
		for sign_: float in [-1.0, 1.0]:
			var seal := row + side * length * r * sign_
			out.append(VoxelShape.cube(seal + UP * step * 0.15, step * 0.73, rim, 0.91))
			var lift := closure * (0.15 + 0.085 * sin(i * 2.97 + t * 4.8))
			var slab := seal + side * step * sign_ * (0.73 + 0.47 * closure) + UP * lift * r
			out.append(VoxelShape.cube(slab, step * 1.17, ASH if i % 3 else Hands.JOINT, 0.0, 0.67))
			if i % 2 == 0:
				out.append(VoxelShape.cube(slab + UP * step * 0.57, step * 0.58, Hands.IVORY, 0.0))
	for end: float in [-1.0, 1.0]:
		for j in range(-2, 3):
			var p := at + forward * end * r * 0.913 + side * j * r * 0.16 + UP * r * 0.053
			out.append(VoxelShape.cube(p, r * 0.162, rim, 0.91))
			if end > 0.0 and abs(j) <= 1:
				var prong := 5 if j == 0 else 3
				for i in prong:
					out.append(VoxelShape.cube(p + UP * r * 0.094 * (1.0 + i), r * 0.107, ASH if i < prong - 1 else MILK, 0.19))


static func _arms(out: Array, at: Vector3, dir: Vector3, u: float, r: float, up: bool) -> void:
	for sign_: float in [-1.0, 1.0]:
		var side := dir.cross(UP) * sign_
		var reach := 0.67 - 0.405 * u
		var wrist := at + side * reach * r + dir * 0.17 * sign_ + UP * (0.05 + 0.24 * u)
		var fingers := (UP * (0.75 if up else 0.43) - side * (0.37 if up else 0.85)).normalized()
		Hands.hand(out, wrist, fingers, -side, 1.14, u, sign_)


static func _pass(out: Array, at: Vector3, t: float, up: bool) -> void:
	# The particles drain into the entrance and erupt from the exit.
	for i in 43:
		var a := 2.399 * i + t * (5.7 if up else -5.7)
		var u := fposmod(t * 1.5 + i * 0.344, 1.0)
		var r := 0.2 + u * 0.41
		var p := at + Vector3(cos(a) * r, (u if up else 1.0 - u) * 1.81, sin(a) * r)
		out.append(VoxelShape.cube(p, 0.093 - t * 0.046, TEAL if i % 3 else MILK, 0.93))


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var dir: Vector3 = c.flat_aim()
	var side := dir.cross(UP)
	var radius := float(c.cfg.mouth_m)
	for g: Dictionary in c.graves:
		if g.stage == "wait":
			continue
		var warning: bool = g.stage == "warn"
		var u := clampf((t - float(g.born)) / maxf(0.001, float(g.until) - float(g.born)), 0.0, 1.0)
		var axis := (g.to - g.base as Vector3).slide(UP).normalized()
		if axis.is_zero_approx():
			axis = dir
		if warning:
			_slabs(out, g.base, axis, radius, t, u, false)
			_arms(out, g.base, axis, u, radius, false)
		elif t - float(g.born) < float(c.cfg.out_s):
			var pass_t := (t - float(g.born)) / float(c.cfg.out_s)
			_pass(out, g.base, pass_t, false)
			_pass(out, g.to, pass_t, true)
		if not g.bone.is_empty():
			_slabs(out, g.to, -axis, radius * 0.9, t, 0.42 if warning else 1.0, true)
			_arms(out, g.to, -axis, u * 0.38 if warning else 0.95, radius, true)
			if warning:
				_crack(out, g.to + UP * 0.06, g.bone.at + UP * 0.11, t)
		elif warning:
			# No bones: a small mouth ABOVE the same spot, teeth pointing down.
			for j in 13:
				var a := TAU * j / 13.0
				var p: Vector3 = g.base + Vector3(cos(a) * 0.45, g.rise + 1.23, sin(a) * 0.45)
				out.append(VoxelShape.cube(p, 0.161, TEAL, 0.88))
				if j % 2 == 0:
					out.append(VoxelShape.cube(p - UP * 0.14, 0.091, Hands.IVORY, 0.0))
	if c.marker.is_finite():
		_slabs(out, c.marker, dir, 0.82, t, 0.33, false)
		_arms(out, c.marker, dir, 0.19, 0.81, true)
	if not c.trap.is_empty():
		_slabs(out, c.trap.at, dir, 0.71, t, 0.14, false)
		if t > float(c.trap.arm):
			_arms(out, c.trap.at, dir, 0.07, 0.87, false)
	for i in c.posts.size():
		var p: Vector3 = c.posts[i]
		_slabs(out, p, dir, 0.46, t, 0.44, false)
		Hands.hand(out, p + UP * 0.25, (UP + dir * 0.36).normalized(), dir, 1.31, 0.32 + 0.26 * sin(t * 4.7 + i), -1.0 if i % 2 else 1.0)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for sign_: float in [-1.0, 1.0]:
			var p: Vector3 = c.source.torso.global_position + side * sign_ * 0.44 - UP * 0.23
			Hands.hand(out, p, UP, -side * sign_, 0.86, 0.64, sign_)
	if not c.jet.is_empty():
		_crack(out, c.jet.from, c.jet.to, t)
