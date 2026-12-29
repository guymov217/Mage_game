extends RefCounted
## Sliding gold calipers. Inward ivory barbs on a twig, a flared
## brass ferrule and two outward shoulders on the heavy shaft.
const GOLD := Color("ffc451")
const IVORY := Color("fffae0")
const ROSE := Color("ff5da9")
const DARK := Color("4e2040")
const UP := Vector3.UP


static func notches(out: Array, at: Vector3, x: Vector3, y: Vector3, width: float, t: float, tiny: bool) -> void:
	var sign_k := -1.0 if tiny else 1.0
	for side: float in [-1.0, 1.0]:
		for step in 2:
			var slide := fposmod(t * 1.7 + step * 0.5, 1.0)
			var a := at + x * side * width * (1.12 + sign_k * (slide - 0.5) * 0.53)
			for i in range(-4, 5):
				var p := a + (y * i - x * side * sign_k * absi(i)) * width * 0.065
				out.append(VoxelShape.cube(p, width * 0.092, IVORY if i == 0 else GOLD, 0.64 + sin(PI * slide)))


static func crown(out: Array, a: Vector3, b: Vector3, tiny: bool, t: float) -> void:
	var axis := a.direction_to(b)
	var cross := axis.cross(UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var w := 0.038 if tiny else 0.095
	for i in 6:
		var spoke := cross.rotated(axis, i * TAU / 6.0 + 0.46 * t)
		for j in 6:
			var u := j / 5.0
			var flare := (1.0 - u if tiny else u * u) * (1.0 if i % 2 else 1.46)
			var p := b - axis * (1.0 - u) * w * 2.8 + spoke * w * (0.39 + flare)
			out.append(VoxelShape.cube(p, w * (0.42 if tiny else 0.63), IVORY if j == 5 else (DARK if j < 2 else GOLD), 0.83))
	for i in 11:
		var u := fposmod(t * 1.58 + i / 11.0, 1.0)
		var p := a.lerp(b, 1.0 - u if tiny else u) + cross.rotated(axis, u * TAU * 2.0) * w * 0.64
		out.append(VoxelShape.cube(p, w * 0.42, ROSE, 1.58))


static func paint(c: Node, out: Array) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	if not c.pane.is_empty():
		notches(out, c.pane.at, side, UP, c.pane.r, c.age, c.small)
	if c.tower.is_finite():
		notches(out, c.tower, side, UP, 0.74, c.age, c.small)
	if not c.trap.is_empty():
		notches(out, c.trap.at + UP * 0.09, side, c.flat_aim(), 0.82, c.age, c.small)
	if not c.jet.is_empty():
		notches(out, c.jet.from.lerp(c.jet.to, 0.68), side, UP, 0.34, c.age, c.small)
	for g in c.grips.values():
		if g.live(c):
			crown(out, g.anchor(), g.tip(), g.tiny, c.age - g.born)
			notches(out, g.tip(), side, UP, 0.22 if g.tiny else 0.37, c.age, g.tiny)
