extends RefCounted
## A marionette flying skull first inside an outstretched violet palm.
## The reverse order is a hooked spear that closes into a rib cage.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
const Bone := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP
const BONES := [Bone.BONE, Bone.IVORY, Bone.JOINT]
const PALM := [Hand.DEEP, Hand.MAIN, Hand.RIM]


static func print_of() -> Dictionary:
	return {"kind": "plaster", "colors": PALM, "cold": [Hand.DEEP, Hand.DARK], "emit": 0.24,
		"size": 0.055, "fill": 0.12, "climb_s": 0.19, "burn_s": 0.31, "linger_s": 0.48,
		"top": 0.92, "run_m": 0.11, "sheen": 0.45}


static func palm(t: float, _speed: float) -> Array:
	var out := []
	Hand.cubes(out, Transform3D.IDENTITY, 0.61, 0.46 + 0.15 * sin(4.2 * t))
	return out


static func _diver(out: Array, at: Vector3, dir: Vector3, t: float, k: float, folded: bool) -> void:
	var side := dir.cross(UP).normalized()
	var chest := at - dir * k * 0.067
	var hip := at - dir * k * 0.502
	var head := at + dir * k * 0.209 + UP * 0.083
	Skull.draw(out, head, dir, 0.78 * k, 0.83, 0.12 if folded else 0.94, Hand.RIM)
	Rib.bone(out, hip, head, 0.087 * k, Bone.JOINT)
	for s: float in [-1.0, 1.0]:
		var swing := 0.14 * sin(t * 8.4) * s if not folded else 0.0
		var right := side * s
		for i in 4:
			var root := chest - dir * k * i * 0.102
			var rib := root + (right * (0.234 - i * 0.021) + UP * 0.059) * k
			Rib.bone(out, root, rib, 0.077 * k)
			Rib.bone(out, rib, rib - (UP * 0.158 + right * 0.078) * k, 0.076 * k)
		var arm := chest + right * 0.278 * k
		var elbow := arm + (dir * 0.302 + right * 0.082 + UP * swing) * k
		var wrist := (chest + right * 0.238 * k - UP * 0.364) if folded else elbow + (dir * 0.29 - right * 0.086) * k
		Rib.bone(out, arm, elbow, 0.096 * k)
		Rib.bone(out, elbow, wrist, 0.076 * k)
		Bone.hand(out, wrist, -UP if folded else dir, dir if folded else UP, 0.61 * k, 0.8 if folded else 0.21, s)
		var knee := hip - (dir * 0.36 - right * 0.186 + UP * 0.067) * k
		var heel := knee - (dir * 0.38 + right * 0.076 - UP * (0.173 + swing)) * k
		Rib.bone(out, hip, knee, 0.104 * k)
		Rib.bone(out, knee, heel, 0.082 * k)
		Rib.bone(out, heel, heel - UP * 0.164, 0.107 * k)


static func flying(t: float, _speed: float) -> Array:
	var out := []
	_diver(out, Vector3.ZERO, Vector3.FORWARD, t, 0.97, false)
	Hand.far_cubes(out, Hand.facing(Vector3.BACK * 0.56 + UP * 0.24, Vector3.FORWARD), 0.77, 0.48)
	return out


static func harpoon(t: float, _speed: float) -> Array:
	var out := []
	var side := Vector3(cos(t * 3.3), sin(t * 3.3), 0.0)
	for i in 19:
		var at := Vector3.BACK * (0.072 * i - 0.51)
		out.append(VoxelShape.cube(at, 0.116, BONES[i % 3], 0.0))
		if i < 11:
			var wing := side * sin(PI * i / 14.0) * 0.292
			for n: float in [-1.0, 1.0]:
				out.append(VoxelShape.cube(at + wing * n, 0.096, PALM[i % 3] if i < 6 else Bone.IVORY, 0.29))
	return out


static func hug(out: Array, at: Vector3, way: Vector3, t: float, tight: bool) -> void:
	var side := way.cross(UP)
	var high := at + UP * 0.14
	Skull.draw(out, at - way * 0.35 + UP * 0.36, way, 0.69, 0.6)
	for n: float in [-1.0, 1.0]:
		var root := high - way * 0.32 + side * 0.257 * n
		var elbow := high + way * 0.06 + side * 0.392 * n
		var tip := high + way * 0.297 + side * (0.071 if tight else 0.17) * n
		Rib.bone(out, root, elbow, 0.107)
		Rib.bone(out, elbow, tip, 0.098)
		Bone.hand(out, tip, -side * n, UP, 0.66, 0.81, n)
		var p := at + side * (0.54 + sin(4.0 * t) * 0.018) * n - way * 0.127
		Hand.far_cubes(out, Hand.facing(p, way), 0.61, 0.82 if tight else 0.35, 0.85, n < 0.0)


static func relic(out: Array, at: Vector3) -> void:
	Rib.bone(out, at - Vector3.RIGHT * 0.143, at + Vector3.RIGHT * 0.143, 0.072)
	for n: float in [-1.0, 1.0]:
		out.append(VoxelShape.cube(at + Vector3.RIGHT * n * 0.128, 0.107, Bone.JOINT, 0.0))


static func _posts(c: Node, out: Array, first: bool, t: float) -> void:
	var dir: Vector3 = c.flat_aim()
	var side := dir.cross(UP)
	var rise := lerpf(0.33, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		if first:
			var hook: Vector3 = foot + UP * (1.85 + (1.0 - rise) * 0.91 + 0.21 * (i % 2) + sin(t * 1.8 + i) * 0.06)
			Hand.far_cubes(out, Hand.facing(hook, Vector3.DOWN), 0.72, 0.63)
			Rib.bone(out, hook, hook - UP * 0.58, 0.091)
			Bone.hand(out, hook - UP * 0.79, Vector3.DOWN, dir, 0.97, 0.33)
		else:
			var root := foot + UP * 0.48
			Skull.draw(out, root, dir, 0.97, 0.55)
			for n: float in [-1.0, 1.0]:
				var bend := root + side * n * 0.37 + UP * 0.28 * rise
				var tip := bend + UP * rise * (0.63 + 0.25 * cos(i)) - side * n * 0.18
				Rib.bone(out, root, bend, 0.139)
				Rib.bone(out, bend, tip, 0.115)
				Bone.hand(out, tip, UP, dir, 0.85, 0.22, n)


static func paint(c: Node, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var side := dir.cross(UP)
	var first: bool = c.spec.subject == "telekinesis"
	var t: float = 0.0 if is_instance_valid(c.court.hud) and c.court.hud.reduce_motion else c.age
	_posts(c, out, first, t)
	for e: Dictionary in c.frames:
		if not is_instance_valid(e.w) or e.mode in ["flight", "hug"]:
			continue
		if e.mode == "pin":
			_diver(out, e.w.global_position + UP * 1.16, e.w.face, t, 0.91, true)
		elif e.mode == "held" and c.spec.form == "beam":
			_diver(out, e.w.global_position + UP * 0.88, dir, t, 0.89, false)
		else:
			Rib.body(out, e.w, t, Rib.Role.SLING if first else Rib.Role.WRESTLER, e.w.palm)
			if e.mode == "held":
				var at: Vector3 = e.w.global_position + UP * 1.84
				Hand.far_cubes(out, Hand.facing(at, Vector3.DOWN), 0.72, 0.51)
	if not c.jet.is_empty():
		var n := clampi(ceili(c.jet.from.distance_to(c.jet.to) * 7.5), 6, 128)
		for i in n:
			var u := float(i) / n
			var lip: Vector3 = c.jet.from.lerp(c.jet.to, u)
			out.append(VoxelShape.cube(lip + side * sin(u * 17.0 + t * 2.2) * 0.135, 0.103, PALM[i % 3], 0.5))
			if i % 3 != 0:
				out.append(VoxelShape.cube(lip, 0.083, Bone.IVORY, 0.0))
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at
		for n: float in [-1.0, 1.0]:
			var a := foot + side * n * 0.58 + UP * 0.121
			Rib.bone(out, a, foot - dir * 0.55 + UP * 0.089, 0.132)
			Bone.hand(out, a, dir, UP, 0.94, 0.16, n)
		Hand.far_cubes(out, Hand.facing(foot + UP * (1.81 if first else 0.21), Vector3.DOWN), 0.62, 0.29)
	if c.coat > 0.0 and is_instance_valid(c.source):
		hug(out, c.source.torso.global_position, dir, t, false)
	for e: Dictionary in c.prints:
		var u := clampf(float(c.age - e.t) / 0.4, 0.0, 1.0)
		Hand.far_cubes(out, Hand.facing(e.at, e.dir), 0.56 - 0.38 * u, 0.74, 1.0 - u)
