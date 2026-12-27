extends RefCounted
const A := preload("res://scripts/duel/pairs/winter_bind_art.gd")
const UP := Vector3.UP
const BARK := Color("344b51")


static func bud(t: float, speed: float) -> Array:
	var out := []
	for j in 8:
		var u := j / 7.0
		var centre := Vector3.BACK * (u * 0.49 - 0.23)
		A.cube(out, centre, 0.119, A.ICE[2 if j % 2 else 3], 0.62)
		for i in 5:
			var way := Vector3.RIGHT.rotated(Vector3.BACK, i * TAU / 5.0 + t * 4.3 + u * 0.84)
			A.cube(out, centre + way * (0.06 + sin(u * PI) * 0.132), 0.106, A.SAP[1 + (i + j) % 3])
	for j in 19:
		var u := j / 18.0
		var axis := Vector3.RIGHT.rotated(Vector3.BACK, u * TAU * 1.06 - t * 6.2)
		var tip := Vector3.BACK * (0.22 + u * minf(0.84, speed * t)) + axis * 0.19
		A.cube(out, tip, 0.104 - u * 0.061, A.PEARL if j % 4 else A.SAP[2], 0.42)
	return out


static func _fern(out: Array, foot: Vector3, axis: Vector3, high: float, reach: float, t: float) -> Vector3:
	var peak := foot
	for i in 11:
		var v := i / 10.0
		peak = foot + UP * high * sin(v * 1.34) + axis * reach * v
		A.cube(out, peak, 0.133 - 0.054 * v, BARK if i < 3 else A.SAP[2 if i % 3 else 1])
		if i < 2:
			continue
		var side := axis.cross(UP) * (1.0 if i % 2 else -1.0)
		var bend := axis * 0.078 + side * (0.126 + sin(t * 2.6 + i) * 0.034)
		A.cube(out, peak + bend, 0.121 - v * 0.02, A.SAP[2])
		A.cube(out, peak + bend * 1.63 + UP * 0.082, 0.084, A.ICE[2], 0.29)
		A.cube(out, peak + bend * 1.78 + UP * 0.14, 0.056, A.PEARL, 0.64)
	return peak


static func _lace(out: Array, tip: Vector3, side: Vector3, radius: float, t: float) -> void:
	for i in 15:
		var a := TAU * i / 15
		var edge := side * cos(a) + UP * sin(a)
		A.cube(out, tip + edge * radius, radius * 0.49, A.ICE[3] if i % 3 else A.ICE[1], 0.36)
		if i % 5 == 0:
			A.cube(out, tip + edge * radius * 1.37, radius * 0.4, A.MINT, 0.62)
	A.cube(out, tip + UP * sin(t * 3.16) * 0.04, radius * 0.62, A.MINT, 0.72)


static func paint(c: Node, out: Array) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var t := float(c.age)
	var growth := smoothstep(0.0, 0.28, t)
	for i in c.hedge.size():
		var foot: Vector3 = c.hedge[i]
		var height := growth * (float(c.cfg.wall_h) + cos(i * 1.84) * 0.137)
		var tip := _fern(out, foot, side, height, 0.56, t + i)
		_fern(out, foot, -side, height * 0.68, 0.47, t - i)
		_lace(out, tip + UP * 0.138, side, 0.162, t + i)
	if c.plant.is_finite():
		var top: Vector3 = c.plant
		var rise := smoothstep(0.0, float(c.cfg.bud_s), t - float(c.root_at))
		for j in 13:
			var v := j / 12.0
			top = c.plant + UP * v * float(c.cfg.pod_h) * rise + side * (sin(v * 4.8) * 0.16)
			A.cube(out, top, 0.183 - 0.072 * v, BARK if j % 3 else A.SAP[1])
			if j > 2 and j % 2 == 0:
				var axis := side.rotated(UP, j * 1.28)
				var branch := _fern(out, top, axis, 0.42 * rise, (1.09 - v * 0.61) * rise, t + j)
				_lace(out, branch + UP * 0.112, axis, 0.125, t)
		_lace(out, top + UP * 0.35, side, 0.246, t)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		for i in 22:
			var u := fposmod(t * 0.76 + i / 22.0, 1.0)
			var pos: Vector3 = c.source.torso.global_position + Vector3.RIGHT.rotated(UP, i * 2.4 + u * 1.18) * 0.33 + UP * (u - 0.58)
			A.cube(out, pos, 0.063, A.ICE[2] if i % 3 else A.SAP[3], 0.42)
	for mark: Dictionary in c.seals.values():
		if not is_instance_valid(mark.part):
			continue
		var p: VoxelPart = mark.part
		var edge := p.global_transform.orthonormalized()
		var radius := maxf(p.half_ext.x, p.half_ext.z) + 0.035
		var pulse := smoothstep(0.0, 0.19, t - float(mark.born))
		for j in 3:
			for i in 14:
				var axis := Vector3.RIGHT.rotated(UP, i * TAU / 14 + j * 0.4)
				var point := edge * (axis * radius * (1.0 - 0.19 * j) - UP * (p.half_ext.y + 0.055 * j - 0.06))
				A.cube(out, point, radius * 0.56 * pulse, A.SAP[2] if j == 0 else A.ICE[2 + i % 2], 0.34)
