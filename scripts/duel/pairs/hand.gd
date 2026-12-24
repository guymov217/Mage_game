extends RefCounted
## Telekinesis's own matter: a closed violet hand. A solid palm, four fingers and a thumb of voxels round a dark heart, with
## a bright rim. `curl` 0 is open, 1 is a shut fist. Told from air by shape: it closes, it holds still, it glows.
const DARK := Color("1c0a33")
const DEEP := Color("5a22a8")
const MAIN := Color("9b4dff")
const RIM := Color("d9b3ff")


## Cubes in the hand's frame: palm at the origin, fingers toward -Z, back of the hand up.
static func cubes(out: Array, t: Transform3D, size: float, curl: float, power := 1.0, left := false) -> void:
	var s := size / 7.0
	var flip := -1.0 if left else 1.0
	for x in 5:
		for z in 5:
			for y in 2:
				if (x in [0, 4]) and z == 4:
					continue
				var heart := y == 0 and x in [1, 2, 3] and z in [1, 2, 3]
				var edge: bool = x in [0, 4] or z in [0, 4]
				_put(out, t, Vector3((x - 2) * flip, y * 0.9 - 0.45, z - 2) * s, s * 1.08, DARK if heart else (MAIN if edge else DEEP), 0.0 if heart else (0.9 if edge else 0.35) * power)
	for f in 4:
		var x := (f * 1.32 - 2.0) * flip
		var long := 5 if f in [1, 2] else 4
		var at := Vector3(x, 0.1, -2.6)
		var pitch := 0.0
		for k in long:
			pitch += curl * (0.62 if k > 0 else 0.35)
			_put(out, t, at * s, s * (1.06 - 0.09 * k), MAIN if k % 2 == 0 else DEEP, (0.95 if k % 2 == 0 else 0.4) * power)
			if k == long - 1:
				_put(out, t, (at + Vector3(0, 0.35, -0.3)) * s, s * 0.62, RIM, 1.5 * power)
			at += Vector3(0, -sin(pitch), -cos(pitch)) * 0.98
	var th := Vector3(-2.9 * flip, -0.2, 0.6)
	var a := curl * 0.5
	for k in 4:
		_put(out, t, th * s, s * (1.08 - 0.08 * k), MAIN if k % 2 == 0 else DEEP, 0.8 * power)
		a += curl * 0.45
		th += Vector3((-0.6 * (1.0 - curl) + 0.75 * curl) * flip, -sin(a) * 0.8, -0.85)


static func _put(out: Array, t: Transform3D, at: Vector3, size: float, c: Color, emit: float) -> void:
	out.append(VoxelShape.cube(t * at, size, c, emit))


## A frame at `at` whose fingers point along `way`.
static func facing(at: Vector3, way: Vector3) -> Transform3D:
	var up := Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT
	return Transform3D(Basis.looking_at(way.normalized(), up), at)
