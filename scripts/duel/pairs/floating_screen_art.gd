extends RefCounted
## A string of blue water lenses. Each one has a rolling white
## meniscus and a trembling lilac fringe. Gaps stay legible at range.
const UP := Vector3.UP
const WHITE := Color("d7fcff")
const BLUE := Color("2ab9ff")
const RIM := Color("e6d8ff")
const DEEP := Color("1849ae")
const WATER := [WHITE, BLUE, DEEP, Color("87e6ff")]


static func wash() -> Dictionary:
	return {"kind":"plaster", "colors":[BLUE, RIM, WHITE], "cold":[DEEP, BLUE], "run_m":-0.51,
		"fill":0.21, "emit":0.77, "climb_s":0.13, "burn_s":0.32, "linger_s":0.67, "size":0.063}


static func jet(t: float, speed: float) -> Array:
	var out := []
	for i in 18:
		var u := i / 18.0
		var stem := Vector3.BACK * (u * minf(t * speed, 1.82) - 0.12)
		var twist := Vector3.RIGHT.rotated(Vector3.BACK, u * 10.4 - t * 15.0)
		for k in 3:
			var ray := twist.rotated(Vector3.BACK, k * TAU / 3.0)
			var offset := ray * (0.09 + u * 0.12)
			out.append(VoxelShape.cube(stem + offset, 0.139 - u * 0.082, RIM if k == 2 else WATER[(i + k) % 4], 0.55, 1.0, 1.0))
		if i < 9:
			out.append(VoxelShape.cube(stem, 0.155, WHITE if i == 0 else DEEP, 0.22))
	return out


static func _lens(out: Array, centre: Vector3, axis: Vector3, r: float, t: float) -> void:
	var sway := sin(t * 6.1) * 0.073
	var edge := UP * (1.0 - sway)
	var side := axis * (1.0 + sway)
	for i in 19:
		var a := TAU * i / 19.0
		var d := side * cos(a) + edge * sin(a)
		out.append(VoxelShape.cube(centre + d * r, 0.345 * r, RIM if i % 3 != 0 else WHITE, 0.85, 1.0, 0.84))
	for i in 5:
		var x := (i - 2) * 0.31
		var fill := centre + side * r * x
		var level := r * (0.11 + 0.19 * cos(t * 4.32 + x * 3.6))
		for j in 3:
			var p := fill + UP * (level - j * 0.31 * r)
			out.append(VoxelShape.cube(p, 0.36 * r, BLUE if j == 0 else DEEP, 0.39, 1.0, 1.0))
	# Curved second lip, visible from the side too.
	for i in 11:
		var d := axis.cross(UP) * cos(i * 0.55) + UP * sin(i * 0.55)
		out.append(VoxelShape.cube(centre + d * 0.82 * r, r * 0.29, BLUE if i > 5 else WHITE, 0.38))
	var lift := fposmod(t * 0.73, 1.0)
	out.append(VoxelShape.cube(centre + UP * r * (1.12 + lift * 0.87), r * 0.25 * (1.0 - lift), RIM, 1.23))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var axis: Vector3 = c.flat_aim().cross(UP)
	for b: Dictionary in c.beads:
		_lens(out, b.at, axis, b.r, t + float(b.seed) * 0.31)
	for q: Dictionary in c.falls:
		var u := clampf((t - float(q.born)) / float(q.time), 0.0, 1.0)
		var at: Vector3 = q.from.lerp(q.to, u * u)
		if q.ice:
			for i in 6:
				var ray := axis.rotated(UP, i * TAU / 6.0)
				out.append(VoxelShape.cube(at + ray * 0.099, 0.166, WHITE if i % 2 else BLUE, 0.42))
		else:
			for i in 5:
				out.append(VoxelShape.cube(at + UP * (i * 0.082), 0.19 - i * 0.029, WATER[i % 4], 0.43))
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.084), 3, 184)
		for i in n:
			var u := float(i) / n
			var curl := axis.rotated(c.jet.dir, t * 14.7 - u * 33.21) * 0.088
			out.append(VoxelShape.cube(a.lerp(b, u) + curl, 0.106, BLUE if i % 3 else RIM, 0.74))
	if not c.trap.is_empty():
		for i in 7:
			var ray := axis.rotated(UP, TAU * i / 7.0)
			var foot: Vector3 = c.trap.at
			var p := foot + ray * (float(c.trap.r) * 0.73) + UP * (0.265 + sin(t * 3.9 + i) * 0.13)
			_lens(out, p, ray.cross(UP), 0.136, t + i)
	for q: Dictionary in c.rises:
		if not is_instance_valid(q.f):
			continue
		for j in 19:
			var u := fposmod(t + j / 19.0, 1.0)
			var ray := axis.rotated(UP, j * 2.4 + u * 2.4)
			var centre: Vector3 = q.f.torso.global_position
			out.append(VoxelShape.cube(centre + ray * 0.35 + UP * (u - 0.91), 0.075, RIM if j % 2 else BLUE, 0.82))
