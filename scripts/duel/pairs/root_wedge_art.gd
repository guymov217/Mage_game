extends RefCounted
## Branches have a forked outline at range. Flowering follows the fuse,
## from the plugged seam out to its extremities, including in still mode.
const B := preload("res://scripts/duel/pairs/earth_bloom.gd")
const UP := Vector3.UP


static func flower(out: Array, p: Vector3, n: Vector3, size: float, k: float) -> void:
	if size <= 0.004:
		return
	var side := n.cross(UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	for j in 5:
		var d := side.rotated(n, TAU * j / 5.0)
		var tip := p + size * (d * (0.57 + k * 0.56) + n * (1.02 - k * 0.74))
		out.append(VoxelShape.cube(tip, size, B.BUD[j % 3], 0.19 + 0.18 * k))
	out.append(VoxelShape.cube(p + n * size * 0.63, size * 0.98, B.HONEY, 0.83))


static func sprout(out: Array, a: Vector3, v: Vector3, n: Vector3, width: float, progress: float, t: float) -> void:
	if progress < 0.04:
		return
	var elbow := a + v * 0.47 + n * width * 1.8
	var top := a + v + n * width
	B.cord(out, a, a.lerp(elbow, minf(1.0, progress * 2.0)), width, 0.0, t, false)
	if progress < 0.49:
		return
	B.cord(out, elbow, elbow.lerp(top, progress * 2.0 - 1.0), width * 0.86, 0.0, t, false)
	var leaf := v.normalized().cross(n)
	B.sprig(out, elbow, leaf, width * progress, B.LEAF)
	B.sprig(out, elbow, -leaf, width * progress, B.LIME)
	flower(out, top, n, width * 1.18 * smoothstep(0.72, 1.0, progress), progress)


static func paint(c: Node, out: Array) -> void:
	var t: float = 0.0 if B.calm(c) else c.age
	var along: Vector3 = c.flat_aim()
	var side := along.cross(UP)
	for i in c.posts.size():
		var foot: Vector3 = c.posts[i]
		var k := smoothstep(0.0, 0.21, float(c.age) - i * 0.009)
		var h := (1.46 + 0.17 * sin(i * 2.1)) * k
		for j in 4:
			var at := foot + UP * (0.12 + 0.16 * j) + side * (j % 2 - 0.5) * 0.14
			out.append(VoxelShape.cube(at, 0.262 - 0.025 * j, B.SHELL[(i + j) % 4], 0.08))
		var fork := foot + UP * h * 0.53 + side * sin(i * 2.7) * 0.1
		B.cord(out, foot + UP * 0.15, fork, 0.124, 0.0, t)
		for sign_: float in [-1.0, 1.0]:
			sprout(out, fork, side * 0.29 * sign_ + UP * h * (0.51 + sign_ * 0.11), -along, 0.083, k, t + i)
		if i > 0:
			var back: Vector3 = c.posts[i - 1]
			B.cord(out, fork, back + UP * h * 0.42, 0.063, 0.18, t)
	if not c.trap.is_empty() or c._risen:
		var foot: Vector3 = c.trap.at if not c.trap.is_empty() else c._grip_point
		var scale_ := 1.0 if c._risen else 0.61
		for i in 3:
			var radial := along.rotated(UP, TAU * i / 3.0)
			var top := foot + (radial * 0.52 + UP * 0.55) * scale_
			out.append(VoxelShape.cube(foot + radial * 0.21 + UP * 0.096, 0.226, B.SHELL[i], 0.12))
			B.cord(out, foot + UP * 0.13, top, 0.082, 0.087, t)
			flower(out, top, UP, 0.078, 0.28)
		if not c._rune_host.is_empty():
			B.cord(out, foot + UP * 0.15, c._rune_host.at, 0.058, 0.05, t)
	for pod: Dictionary in c.pods:
		var u := clampf((float(c.age) - float(pod.born)) / float(c._delay), 0.0, 1.0)
		var n: Vector3 = pod.normal
		var radial := n.cross(UP if absf(n.y) < 0.83 else along).normalized()
		var centre: Vector3 = pod.at + n * 0.073
		# A split husk. The seam visibly widens before it leverages the stone.
		for j in 6:
			var d := radial.rotated(n, TAU * j / 6.0)
			var p := centre + d * (0.13 + 0.12 * u) + n * (u * u * 0.113)
			out.append(VoxelShape.cube(p, 0.176 - u * 0.04, B.SHELL[j % 4], 0.073))
			var reach := (0.58 + 0.18 * sin(2.67 * j)) * (1.3 if pod.pry else 1.0)
			sprout(out, p, d * reach, n, 0.059, smoothstep(0.02 * j, 0.81 + 0.03 * j, u), t)
		flower(out, centre + n * 0.19, n, 0.112, u)
		if pod.pry and (pod.foot as Vector3).is_finite():
			var foot: Vector3 = pod.foot + UP * 0.07
			B.cord(out, foot, foot.lerp(centre, smoothstep(0.0, 0.57, u)), 0.073, 0.0, t)
	for g: Node in c.catches:
		if not is_instance_valid(g) or g.done:
			continue
		for j in 4:
			var radial := along.rotated(UP, TAU * j / 4)
			var p: Vector3 = g.anchor + radial * 0.19 + UP * 0.092
			flower(out, p, UP, 0.068, 1.0)
