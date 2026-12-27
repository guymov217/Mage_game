extends RefCounted
## A stream of curved filings, stepped vanes and suspended horseshoe poles.
## The clinging pieces are physical rubble, rimmed here with blue steel.
const UP := Vector3.UP
const STEEL := [Color("283442"), Color("4c667e"), Color("91aabe"), Color("bbd1dc")]
const EDGE := Color("effaff")
const BLUE := Color("64bddc")
const COPPER := Color("c97849")


static func dust() -> Dictionary:
	return {"kind": "plaster", "colors": STEEL, "cold": [STEEL[0], STEEL[1]], "emit": 0.09,
		"size": 0.055, "fill": 0.084, "climb_s": 0.21, "burn_s": 0.33, "linger_s": 0.49,
		"top": 0.93, "run_m": 0.17, "sheen": 0.87}


static func _shoe(out: Array, base: Vector3, axis: Vector3, right: Vector3, k: float, open: bool) -> void:
	for i in 13:
		var a := PI * i / 12.0
		var radial := right * cos(a) - axis * sin(a)
		var p := base + radial * 0.33 * k
		out.append(VoxelShape.cube(p, 0.155 * k, STEEL[1 + i % 3], 0.0, 1.0, 0.82))
		if i % 3 == 0:
			out.append(VoxelShape.cube(p - radial * 0.091 * k, 0.081 * k, COPPER, 0.05))
	for n: float in [-1.0, 1.0]:
		for j in 4:
			var p := base + (axis * (j + 1) * 0.113 + right * 0.33 * n) * k
			var col: Color = BLUE if n < 0.0 else COPPER
			out.append(VoxelShape.cube(p, 0.157 * k, col if j > 1 else STEEL[2], 0.22 if open else 0.04))


static func paint(c: Node, out: Array) -> void:
	var dir: Vector3 = c.flat_aim()
	var side := dir.cross(UP)
	var t: float = 0.0 if is_instance_valid(c.court.hud) and c.court.hud.reduce_motion else c.age
	for g: Dictionary in c.wind.gusts:
		var front: float = c.wind.head(g)
		var tail: float = c.wind.tail(g)
		var spread: float = g.half
		for j in 15:
			var angle := spread * (j / 7.5 - 1.0)
			var way: Vector3 = g.dir.rotated(UP, angle)
			if g.ring:
				way = Vector3.FORWARD.rotated(UP, angle)
			for i in 7:
				var d := lerpf(front, tail, i / 7.0)
				var at: Vector3 = g.from + way * d + UP * sin(j * 2.7 + d) * 0.219
				at += way.cross(UP) * sin(i * 0.64) * 0.14
				out.append(VoxelShape.cube(at, 0.121 - i * 0.009, EDGE if i < 2 else STEEL[2], 0.16))
	for i in c.posts.size():
		var at: Vector3 = c.posts[i]
		var axis := UP if i % 2 == 0 else -UP
		_shoe(out, at + axis * 0.25, axis, side, 1.11, true)
		for n in 3:
			for j in 11:
				var u := j / 10.0
				var a := t * 2.45 + u * 4.31 + n * TAU / 3.0
				var p := at + UP * (1.88 * u - 0.89) + side.rotated(UP, a) * (0.17 + 0.24 * u)
				out.append(VoxelShape.cube(p, 0.083, EDGE if j % 4 == 0 else BLUE, 0.18))
	if not c.trap.is_empty():
		_shoe(out, c.trap.at + UP * 0.13, dir, side, 1.63, false)
		for i in 9:
			var at: Vector3 = c.trap.at + UP * 0.078 + dir * 0.18 + side * (i - 4) * 0.084
			out.append(VoxelShape.cube(at, 0.079, EDGE if i % 2 == 0 else STEEL[1], 0.19))
	if not c.jet.is_empty():
		var n := clampi(ceili(c.jet.from.distance_to(c.jet.to) * 7.0), 8, 112)
		for i in n:
			var p: Vector3 = c.jet.from.lerp(c.jet.to, float(i) / n)
			var wing := side.rotated(dir, i * 0.29 + t * 2.57) * 0.119
			out.append(VoxelShape.cube(p + wing, 0.121, STEEL[i % 4], 0.09))
			out.append(VoxelShape.cube(p - wing, 0.079, EDGE, 0.21))
	if c.coat > 0.0 and is_instance_valid(c.source):
		_shoe(out, c.source.torso.global_position - dir * 0.25, UP, side, 0.96, true)
	for mark: Dictionary in c.marks:
		if not is_instance_valid(mark.tile.p):
			continue
		var anchor: Vector3 = mark.tile.p.to_global(mark.tile.ad.pts[mark.tile.i])
		_shoe(out, anchor - dir * 0.135, UP, side, 0.48, true)
		for e: Dictionary in mark.items:
			if not is_instance_valid(e.b):
				continue
			var p: Vector3 = e.b.global_position
			var basis: Basis = e.b.global_transform.basis
			for j in 4:
				var offset := basis.x * (j - 1.5) * 0.047 + basis.y * 0.057
				out.append(VoxelShape.cube(p + offset, 0.061, STEEL[1 + j % 3], 0.11, 0.98, 0.83))
			if not e.snap:
				for j in 5:
					out.append(VoxelShape.cube(p - e.b.linear_velocity * 0.015 * j, 0.076 - j * 0.009, EDGE, 0.18))
