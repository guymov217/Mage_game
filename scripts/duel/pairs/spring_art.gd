extends RefCounted
const A := preload("res://scripts/duel/pairs/water_garden_art.gd")
const UP := Vector3.UP


static func pod(t: float, speed: float) -> Array:
	var out := []
	# A blue kernel inside four pointed green husks, with petals peeling
	# away from the tail. Long axis follows the real projectile velocity.
	for j in 8:
		var u := j / 7.0
		var at := Vector3.BACK * (u * 0.57 - 0.27)
		A.cube(out, at, 0.113, A.SURF[3 if j % 3 == 0 else 2], 0.78)
		for i in 4:
			var a := TAU * i / 4.0 + t * 5.0 + u * 1.1
			var radius := 0.061 + 0.135 * sin(u * PI)
			A.cube(out, at + Vector3(cos(a), sin(a), 0.0) * radius, 0.115 - 0.04 * u, A.PETAL[(i + j) % 3], 0.28)
	for i in 11:
		var u := fposmod(t * 2.3 + i / 11.0, 1.0)
		var tip := Vector3(cos(i * 2.4) * 0.26, sin(i * 2.4) * 0.26 - u * u * 0.17, minf(speed * t, 0.81) * u + 0.16)
		A.cube(out, tip, 0.092 - 0.067 * u, A.PETAL[3] if i % 2 == 0 else A.SURF[1], 0.59)
	return out


static func _flower(out: Array, tip: Vector3, side: Vector3, rad: float, phase: float) -> void:
	var lift := sin(phase) * 0.18
	var across := side.cross(UP)
	for i in 5:
		var way := side.rotated(UP, i * TAU / 5.0)
		var a := tip + way * rad
		A.cube(out, a, rad * 1.22, A.PETAL[1], 0.24)
		A.cube(out, a + way * rad * 0.68 + UP * rad * (0.53 + lift), rad * 0.96, A.PETAL[2], 0.36)
	A.cube(out, tip + UP * rad, rad * 1.39, A.PETAL[3], 0.76)
	A.cube(out, tip + UP * (rad * 1.8) + across * rad * 0.33, rad * 0.69, A.SURF[3], 0.95)
	for i in 3:
		var u := fposmod(i / 3.0 + phase * 0.22, 1.0)
		A.cube(out, tip + side * (0.23 * sin(u * PI + phase)) - UP * u * 0.91, 0.079 - 0.038 * u, A.SURF[2], 0.66)


static func _bough(out: Array, foot: Vector3, axis: Vector3, height: float, dir: float, t: float) -> Vector3:
	var top := foot
	for i in 12:
		var u := (i + 1) / 12.0
		top = foot + axis * (dir * u * u + sin(t * 2.2 + u * 6.0) * u * 0.044) + UP * height * u
		A.cube(out, top, 0.161 - 0.061 * u, A.BARK if i % 3 else A.PETAL[0], 0.08)
		if i % 3 == 0:
			var leaf := axis * (0.146 if i % 2 else -0.146) + UP * 0.054
			A.cube(out, top + leaf, 0.155, A.PETAL[0])
			A.cube(out, top + leaf * 1.62, 0.12, A.PETAL[2], 0.33)
	return top


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var side: Vector3 = c.flat_aim().cross(UP)
	var growth := smoothstep(0.0, 0.26, t)
	# Low, broad flowering hedge with interwoven diagonal branches.
	# The crest is broken by the occasional upright seed-lantern.
	for i in c.banks.size():
		var foot: Vector3 = c.banks[i]
		var h := growth * (float(c.cfg.height_m) - 0.34 + 0.12 * cos(i * 3.1))
		var top := _bough(out, foot, side, h, 0.28, t + i)
		_bough(out, foot, side, h * 0.78, -0.39, t + 0.54 + i)
		_flower(out, top, side, 0.134, t * 2.7 + i)
		if i % 3 == 1:
			var stem := _bough(out, top, side, 0.51 * growth, -0.25, t + i)
			_flower(out, stem, side, 0.093, t * 2.2 + i)
	if c.plant.is_finite():
		var rise := smoothstep(0.0, 0.49, t - float(c.planted_at))
		var crown := _bough(out, c.plant, side, 1.34 * rise, 0.08, t)
		for i in 4:
			var spoke := side.rotated(UP, i * PI * 0.5 + 0.38)
			var tip := _bough(out, crown, spoke, (0.56 if i % 2 else 0.83) * rise, 0.63 * rise, t + i)
			_flower(out, tip, spoke, 0.165 * rise, t * 2.65 + i)
			for j in 9:
				var u := fposmod(j / 9.0 + t * 0.68, 1.0)
				var drop := tip.lerp(c.plant, u * u) + spoke * (sin(u * PI) * 0.6)
				A.cube(out, drop, 0.084, A.SURF[2 if j % 2 else 3], 0.44)
