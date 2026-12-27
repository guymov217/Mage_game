extends RefCounted
## Two split chimneys, a cracked coal seam on the rock and a crown
## of cold flakes. A soot mark travels with the held crystal itself.
const UP := Vector3.UP
const SHALE := [Color("7b482f"), Color("bf7c53"), Color("4c2f36"), Color("e0a473")]
const SOOT := Color("1a1226")
const ASH := Color("84559a")
const PEARL := Color("efc5ff")


static func print_of() -> Dictionary:
	return {"kind":"plaster","colors":[SOOT, ASH, SHALE[0]],"fill":0.129,"size":0.069,"climb_s":0.11,"burn_s":0.14,"linger_s":0.58}


static func flight(t: float, _speed: float) -> Array:
	var out := []
	var b := Basis(Vector3(0.4,0.8,-0.2).normalized(), t * 7.17)
	for i in range(-2,3):
		for j in range(-2,3):
			for z in range(-2,3):
				if i * i + j * j + z * z > 6:
					continue
				var slit := i == (1 if j >= 1 else 0)
				var p := b * Vector3(i, j, z) * (0.072 if slit else 0.087)
				out.append(VoxelShape.cube(p, 0.089, ASH if slit else SHALE[posmod(i + j * 3 + z, 4)], 0.93 if slit else 0.089))
	for i in 13:
		var u := fposmod(t * 3.7 + float(i) / 13.0, 1.0)
		var p := Vector3.RIGHT.rotated(Vector3.FORWARD, i * 2.4) * 0.18 + Vector3.BACK * (0.14 + u * 0.53)
		out.append(VoxelShape.cube(p, 0.084 * (1.0 - u), SOOT if i % 3 else PEARL, 0.37))
	return out


static func _chimney(out: Array, at: Vector3, r: Vector3, d: Vector3, t: float, height: float, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		for j in 6:
			var u := j / 5.0
			var k := 0.12 + 0.085 * absf(sin(u * PI * 1.71 + side * 0.62))
			var p := at + UP * height * (0.073 + 0.143 * j) + r * side * width * k
			out.append(VoxelShape.cube(p, maxf(width * 0.295, height * 0.167), SHALE[posmod(j + int(side),4)], 0.14))
			if j % 2:
				out.append(VoxelShape.cube(p - d * width * 0.138, width * 0.161, SOOT, 0.17))
		var cap := at + r * side * width * 0.235 + UP * height * 0.865
		out.append(VoxelShape.cube(cap, width * 0.351, SHALE[0], 0.12))
		out.append(VoxelShape.cube(cap + UP * width * 0.108, width * 0.272, SOOT, 0.0))
		for i in 9:
			var u := fposmod(t * 0.73 + i / 9.0, 1.0)
			var p := cap + UP * u * width * 0.81 + r * (side * u * 0.33 + sin(i + u * PI) * 0.113) * width
			p += d * cos(u * PI + side * i) * width * 0.104
			out.append(VoxelShape.cube(p, width * (0.172 - u * 0.09), ASH if i % 3 else SOOT, 0.34))
		for j in 4:
			var k := fposmod(t + j * 0.25, 1.0)
			var p := at + UP * height * k + (r * side * 0.066 - d * 0.176) * width
			out.append(VoxelShape.cube(p, width * 0.093, PEARL, 1.1))


static func _splat(out: Array, at: Vector3, r: Vector3, u: float) -> void:
	for i in 19:
		var d := r.rotated(UP, i * 2.399)
		var way := d * (0.22 + (i % 4) * 0.107) + UP * ((i % 5) - 1.3) * 0.14
		var p := at + way * sqrt(u) + UP * u * u * 0.34
		out.append(VoxelShape.cube(p, 0.183 * (1.0 - u), SOOT if i % 3 else ASH, 0.24))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var r := d.cross(UP)
	for q: Dictionary in c.stains:
		var at: Vector3 = q.tip
		out.append(VoxelShape.cube(at, 0.127, SOOT, 0.0))
		for i in 11:
			var n := r.rotated(UP, i * 2.387)
			var u := fposmod(t * 1.51 + i / 11.0, 1.0)
			var point := at + n * (0.068 + u * 0.121) + UP * (u * u * 0.29 - 0.032)
			out.append(VoxelShape.cube(point, 0.087 - 0.056 * u, ASH if i % 3 == 0 else SOOT, 0.22))
	for q: Dictionary in c.puffs:
		_splat(out, q.at, r, clampf((t - float(q.born))/float(c.cfg.puff_s), 0.0, 1.0))
	var k := clampf(t / float(c.cfg.arm_s), 0.12, 1.0)
	if c.chimney.is_finite():
		_chimney(out, c.chimney, r, d, t, k * 2.64, 1.84)
		for i in 15:
			var u := fposmod(t * 0.86 + i / 15.0, 1.0)
			var n := d.rotated(UP, 2.411 * i)
			var p: Vector3 = c.chimney + n * float(c.cfg.rod_m) * u + UP * (1.0 - u * u) * k * 2.53
			out.append(VoxelShape.cube(p, 0.116, SOOT if i % 4 else PEARL, 0.37))
	for foot: Vector3 in c.posts:
		_chimney(out, foot, r, d, t + foot.x, k * float(c.cfg.gate_h), 1.14)
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at
		for side: float in [-1.0, 1.0]:
			_chimney(out, foot + r * side * 0.51, r, d, t, k * 0.398, 0.63)
			for i in 6:
				var p := foot + (d * (i - 2.6) + r * side * (i - 2.6)) * 0.182 + UP * 0.078
				out.append(VoxelShape.cube(p, 0.111, ASH if i % 2 else PEARL, 0.82))
	if not c.ray.is_empty():
		for j in 42:
			var u := fposmod(t * 1.75 + j / 42.0, 1.0)
			var p: Vector3 = c.ray.from.lerp(c.ray.to, u)
			out.append(VoxelShape.cube(p + r * sin(u * 18.4) * 0.056, 0.115, SHALE[j % 4], 0.19))
			out.append(VoxelShape.cube(p - UP * 0.117, 0.072, ASH if j % 4 else PEARL, 0.93))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 34:
			var n := r.rotated(UP, t * 1.59 + i * 2.366)
			var p: Vector3 = c.source.torso.global_position + n * (0.48 + 0.073 * sin(t * 3.41 + i)) + UP * ((i % 9) - 4.0) * 0.11
			out.append(VoxelShape.cube(p, 0.108, SOOT if i % 4 else ASH, 0.29))
	if c.spec.form in ["nova","burst"] and t < float(c.cfg.puff_s) and is_instance_valid(c.source):
		var u := t / float(c.cfg.puff_s)
		for i in 27:
			var n := d.rotated(UP, i * 2.409)
			var radius := float(c.cfg.nova_m) if c.spec.form == "nova" else float(c.cfg.burst_m)
			var p: Vector3 = c.source.torso.global_position + n * u * radius + UP * sin(i + u * PI) * 0.54
			out.append(VoxelShape.cube(p, 0.18 * (1.0 - u), SHALE[i % 4], 0.21))
