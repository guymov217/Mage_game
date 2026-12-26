extends RefCounted
## A gold sickle with the point forged back into a barb. The heel runs
## into a violet eye, where the hand takes hold after the cut.
const Palm := preload("res://scripts/duel/pairs/hand.gd")
const GOLD := Color("ffce44")
const EDGE := Color("fff5aa")
const SHADE := Color("98501a")
const RIM := Color("f1c4ff")
const DARK := Color("461177")


static func blade(out: Array, at: Vector3, way: Vector3, size: float, roll: float) -> void:
	var pose := Palm.facing(at, way)
	pose.basis = pose.basis * Basis(Vector3.FORWARD, roll)
	# The two edges are farthest apart at the heel. The inside ends in
	# a second, shorter point facing forward, visible in silhouette.
	for i in 29:
		var u := i / 28.0
		var a := lerpf(-2.3, 1.91, u)
		var w := sin(PI * u)
		for j in 3:
			var r := 0.53 - j * (0.014 + 0.074 * w)
			var p := Vector3(sin(a) * r, 0, -cos(a) * r)
			var s := size * (0.06 + 0.048 * w)
			out.append(VoxelShape.cube(pose * (p * size), s, [EDGE, GOLD, SHADE][j], 0.84 if j == 0 else 0.22, 1.0, 0.8))
	for i in 7:
		var p := Vector3(-0.36 + 0.036 * i, 0.0, 0.32 - 0.064 * i)
		out.append(VoxelShape.cube(pose * (p * size), size * (0.112 - i * 0.008), GOLD if i < 5 else EDGE, 0.78))
	for i in 12:
		var a := TAU * i / 12.0
		var p := Vector3(0.44 + cos(a) * 0.112, 0, 0.24 + sin(a) * 0.112)
		out.append(VoxelShape.cube(pose * (p * size), size * 0.087, Palm.RIM if i < 5 else Palm.DEEP, 0.7))


static func flying(t: float, speed: float) -> Array:
	var out := []
	var roll := deg_to_rad(30.0) + sin(t * 9.0) * 0.33
	blade(out, Vector3.ZERO, Vector3.FORWARD, 0.96, roll)
	for i in 19:
		var u := i / 18.0
		var a := t * 14.0 - 4.1 * u
		var p := Vector3(0.29 * cos(a), 0.14 * sin(a), u * minf(1.4, speed * 0.09) + 0.17)
		out.append(VoxelShape.cube(p, 0.085 - u * 0.047, GOLD if i % 3 else RIM, 0.73))
	return out


## Open diamond links. Slack bows down, then snaps straight. Each
## second link sits on edge so the tether reads as chain, not a Ray.
static func chain(out: Array, from: Vector3, to: Vector3, taut: float, age: float) -> void:
	var axis := from.direction_to(to)
	if axis.is_zero_approx():
		return
	var face := Palm.facing(from, axis).basis
	var n := clampi(roundi(from.distance_to(to) * 3.8), 2, 44)
	for i in n:
		var u := (i + 0.5) / n
		var p := from.lerp(to, u) + Vector3.DOWN * (1.0 - taut) * 0.59 * sin(u * PI)
		var across := face.x if i % 2 else face.y
		var flash := absf(fposmod(u + age * 2.6, 1.0) - 0.4) < 0.08
		for k in 8:
			var a := TAU * k / 8.0
			var q := p + axis * cos(a) * 0.144 + across * sin(a) * 0.079
			out.append(VoxelShape.cube(q, 0.065, EDGE if flash else (Palm.MAIN if k > 3 else RIM), 0.92 if flash else 0.45))


static func catch_at(out: Array, tip: Vector3, at: Vector3, tangent: Vector3, closing: float, age: float) -> void:
	var d := at.direction_to(tip)
	if d.is_zero_approx():
		return
	var palm := at + d * (0.26 + 0.45 * (1.0 - closing))
	Palm.far_cubes(out, Palm.round_limb(palm, tangent, d, 0.03, 0.63), 0.64, closing)
	if tip.distance_to(palm) > 0.9:
		chain(out, tip + tip.direction_to(palm) * 0.70, palm, closing, age)


static func curtain(out: Array, foot: Vector3, way: Vector3, amount: float, t: float) -> void:
	var top := foot + Vector3.UP * (2.22 * amount)
	chain(out, top, foot + Vector3.UP * 0.16, 1.0, t)
	for i in 3:
		var p := foot.lerp(top, 0.22 + i * 0.32)
		var swing := sin(5.2 * t + i) * 0.37
		blade(out, p, way.rotated(Vector3.UP, swing), 0.6 * amount, PI * 0.5 + swing)
