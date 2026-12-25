extends RefCounted
## Telekinesis's own matter: a closed violet hand. A solid palm, four fingers and a thumb of voxels round a dark heart, with
## a bright rim. `cubes` is the hand held near: a thick palm with a stepped hollow, fingers of two joints, a thumb that crosses
## them. `far_cubes` is the light one, for a row of them across the yard. `curl` 0 is open, 1 is a shut fist. Told from air by shape: it closes, it holds still, it glows.
const DARK := Color("1c0a33")
const DEEP := Color("5a22a8")
const MAIN := Color("9b4dff")
const SOFT := Color("7a38c8")                  # the inside of the fingers
const RIM := Color("d9b3ff")


## Cubes in the hand's frame: palm at the origin, fingers toward -Z, back of the hand up. What it holds lies under the palm.
static func cubes(out: Array, t: Transform3D, size: float, curl: float, power := 1.0, left := false) -> void:
	var s := size / 12.0
	var flip := -1.0 if left else 1.0
	for y in 4:                          # 0 is the face of the palm, 3 the back of the hand
		for z in range(-4, 7):
			# Broad at the knuckles, narrow at the wrist.
			var wide := 4 if z < 1 else (3 if z < 4 else 2)
			for x in range(-wide, wide + 1):
				var out_x := absi(x)
				var rim := out_x == wide or z == -4 or z == 6
				if (y == 0 or y == 3) and out_x == wide and (z == -4 or z >= 4):
					continue               # (rounded corners)
				var deep := maxi(out_x, absi(z))
				if y < 3 and deep < 2 - y:
					continue               # the hollow, one step narrower at every layer
				var floor_ := y < 3 and deep == 2 - y
				if y in [1, 2] and not rim and not floor_:
					continue               # (inside the flesh: nobody sees it)
				var tendon := y == 3 and x % 2 == 0 and z < 3 and not rim
				var knuckle := y == 3 and z == -4
				var c := DEEP.lerp(DARK, 0.45 + 0.25 * y) if floor_ else (RIM if knuckle and x % 2 == 0 else (MAIN if tendon or knuckle or y == 0 else (DEEP.lightened(0.12) if (x + z) % 3 == 0 else DEEP)))
				var up := 0.35 if tendon else 0.0
				_put(out, t, Vector3(x * flip, y - 1.5 + up, z) * s, s * (1.14 if knuckle else 1.0), c, 0.0 if floor_ else (1.2 if c == RIM else (0.5 if c == MAIN else 0.2)) * power)
	for f in 4:
		var x := (f * 2.35 - 3.5) * flip
		_finger(out, t, s, Vector3(x, 0.4, -4.6), 0.12 + curl * 1.15, 0.12 + curl * 2.65, 4 if f in [1, 2] else 3, power)
	# The thumb starts at the side of the palm, comes round under it and crosses the fingers.
	var root := Vector3(-4.9 * flip, -0.9, 1.4)
	var along := Vector3(-0.75 * flip, -0.15, -0.65).slerp(Vector3(0.12 * flip, -0.95, -0.3).normalized(), curl).normalized()
	var tip := Vector3(-0.35 * flip, -0.3, -0.9).slerp(Vector3(0.95 * flip, -0.15, -0.3).normalized(), curl).normalized()
	_segment(out, t, s, root, along, 4, 1.12, power, false)
	_segment(out, t, s, root + along * 4.1, tip, 3, 1.0, power, true)


## Two joints: the first swings from the knuckle, the second folds back toward the palm.
static func _finger(out: Array, t: Transform3D, s: float, root: Vector3, a: float, b: float, long: int, power: float) -> void:
	var one := Vector3(0, -sin(a), -cos(a))
	var two := Vector3(0, -sin(b), -cos(b))
	_segment(out, t, s, root, one, long, 1.06, power, false)
	_segment(out, t, s, root + one * (long + 0.1), two, long, 0.94, power, true)


## One bone of a finger, two cubes thick, with a bright joint where it starts and a bright nail where it ends.
static func _segment(out: Array, t: Transform3D, s: float, root: Vector3, way: Vector3, long: int, fat: float, power: float, last: bool) -> void:
	# `lift` looks away from what the hand holds, so the lit side is always the outside.
	var lift := root + way * long * 0.5 - Vector3(0, -3.0, -3.5)
	lift = (lift - way * lift.dot(way)).normalized()
	var side := lift.cross(way)
	for k in long:
		for a in [-0.5, 0.5]:
			for b in [-0.5, 0.5]:
				var edge: bool = b > 0.0
				var c := RIM if (k == 0 and edge) or (last and k == long - 1 and edge) else (MAIN if edge else SOFT)
				var thin := fat * (1.0 - 0.05 * k if last else 1.0)
				_put(out, t, (root + way * k + (side * a + lift * b) * thin) * s, s * thin, c, (1.2 if c == RIM else (0.5 if c == MAIN else 0.2)) * power)


## The light hand: a sixth of the cubes. For stands seen across the yard.
static func far_cubes(out: Array, t: Transform3D, size: float, curl: float, power := 1.0, left := false) -> void:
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


## A frame that wraps what stands along `bone` at `at`: the back of the hand looks along `out`, the fingers go round it.
static func round_limb(at: Vector3, bone: Vector3, out_way: Vector3, thick: float, size: float) -> Transform3D:
	var x := bone.normalized()
	var y := (out_way - x * out_way.dot(x)).normalized()
	if y.length() < 0.5:
		y = x.cross(Vector3.RIGHT if absf(x.x) < 0.9 else Vector3.BACK).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x, y, z), at + y * (thick + size * 0.16) + z * size * 0.24)
