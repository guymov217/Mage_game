extends RefCounted
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	if is_instance_valid(c.walker):
		Rib.body(out, c.walker, t, Rib.Role.CATCHER, c.walker.palm)
	for e: Dictionary in c.pulses:
		Rib.puff(out, e, t)
	for g: Dictionary in c.wind.gusts:
		var hi: float = c.wind.head(g)
		var lo: float = c.wind.tail(g)
		var lines := 23 if g.ring else 9
		for i in lines:
			var u := (i + 0.5) / lines
			var d: Vector3 = g.dir.rotated(UP, TAU * u if g.ring else lerpf(-float(g.half), float(g.half), u))
			for j in 9:
				var angle := j * 0.58 + 2.6 * i + t * 13
				var r := lerpf(hi, lo, j / 9.0)
				var swirl := (side * cos(angle) + UP * sin(angle)) * (0.164 + 0.03 * (i % 4))
				var p: Vector3 = g.from + d * r + swirl
				out.append(VoxelShape.cube(p, 0.119 - 0.008 * j, Rib.WIND[j % 3], 0.54 if j < 5 else 0.18))
	var rise := lerpf(0.33, 1.0, smoothstep(0.0, float(c.cfg.arm_s), float(c.age)))
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		for j in 16:
			var u := fposmod(j / 16.0 + t * 1.34 + i * 0.11, 1.0)
			var pulse := sin(u * PI)
			var p := foot + UP * rise * u * (1.82 + 0.34 * sin(t * 1.9 + i)) + side * sin(7.4 * u) * 0.14
			p += way * pulse * 0.47
			out.append(VoxelShape.cube(p, 0.089 + pulse * 0.067, Rib.WIND[0] if j % 3 else Rib.GREEN, 0.43))
		Hands.hand(out, foot + UP * rise * (1.09 + 0.22 * sin(t * 3.1 + i)) + way * 0.46, UP, way, 0.64, 0.2 + 0.16 * cos(t * 3.1))
	if not c.trap.is_empty():
		for j: float in [-1.0, 1.0]:
			var root_: Vector3 = c.trap.at + UP * 0.063 + side * j * 0.53
			Hands.hand(out, root_, -side * j, UP, 0.91, 0.16 if t < float(c.trap.arm) else 0.4, j)
			for i in 5:
				var p := root_ + way * i * 0.102 + side * j * i * 0.075
				out.append(VoxelShape.cube(p, 0.101, Rib.EMERALD, 0.62))
	if c._centre.is_finite():
		for i in 11:
			var d := way.rotated(UP, TAU * i / 11.0 + t * 4.1)
			out.append(VoxelShape.cube(c._centre + d * 0.5 + UP * t * 3.1, 0.12, Rib.MINT, 0.82))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: Dictionary in c.source.arm.values():
			var p: VoxelPart = arm.fore
			if is_instance_valid(p) and not p.missing and not p.severed:
				for i in 11:
					var d := way.rotated(UP, i * 0.62 + 3.6 * t)
					out.append(VoxelShape.cube(p.global_position + d * 0.16 + UP * (i - 5) * 0.032, 0.075, Rib.WIND[i % 3], 0.51))
