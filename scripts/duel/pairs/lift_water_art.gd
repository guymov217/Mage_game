extends RefCounted
## A curled, ragged sheet with a palm pushing through its centre.
## The moving highlight runs along the fold. A frozen sheet snaps flat.
const Hand := preload("res://scripts/duel/pairs/hand.gd")
const SEA := [Color("153e96"), Color("2270b9"), Color("32abe8"), Color("86efff")]
const GLASS := [Color("81b8ef"), Color("93d1ff"), Color("ddffff"), Color("f5ffff")]
const FOAM := Color("e8ffff")
const SPARK := Color("ffe372")
const UP := Vector3.UP


static func _sheet(out: Array, frame: Transform3D, width: float, height: float, s: Dictionary, t: float) -> void:
	var cols := clampi(ceili(width / 0.118), 6, 36)
	var rows := clampi(ceili(height / 0.118), 4, 20)
	var step := maxf(width / cols, height / rows)
	var palette := GLASS if s.plate or float(s.chill) > 0.0 else SEA
	for i in range(cols + 1):
		var u := i / float(cols) - 0.5
		for k in range(rows + 1):
			var v := k / float(rows) - 0.5
			var rim := 0.47 + 0.045 * sin(u * 18.0 + t * 6.0)
			if absf(v) > rim and not s.plate:
				continue
			var wave := sin(13.0 * u + 4.0 * v + 9.0 * t)
			var z := 0.0 if s.plate else (0.064 * wave - u * u * 0.56)
			var pt := frame * Vector3(u * width, v * height, z)
			var c: Color = palette[3 if wave > 0.84 else (i + 2 * k) % 3]
			if i in [0, cols] or absf(v) > rim - 1.0 / rows:
				c = FOAM
			var spark := float(s.charge) > 0.0 and (i - k + floori(t * 12.0)) % 11 == 0
			out.append(VoxelShape.cube(pt, step * 1.04, SPARK if spark else c, 1.65 if spark else 0.22, 1.0, 0.9))


static func flying(t: float, _speed: float, s: Dictionary) -> Array:
	var out := []
	var size := clampf(float(s.r), 0.48, 1.1)
	var tilt := 0.28 if s.plate else 0.4 * sin(t * 7.0)
	var frame := Transform3D(Basis(Vector3.FORWARD, tilt), Vector3.ZERO)
	_sheet(out, frame, size * 1.25, size * 0.82, s, t)
	frame.origin = Vector3.BACK * 0.18
	Hand.far_cubes(out, frame, size * 0.72, 0.16)
	return out


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var way: Vector3 = c.flat_aim()
	for scoop: Dictionary in c.fold:
		var u := smoothstep(0.0, 0.25, t)
		var mid: Vector3 = scoop.at.lerp(c.ev.tip, u) + UP * (0.1 + 0.42 * sin(PI * u))
		Hand.far_cubes(out, Hand.facing(mid, UP), 0.48, 0.7 * u)
		for i in range(-6, 7):
			var p := mid + way.cross(UP) * (i / 6.0) * float(scoop.r) * (1.0 - u)
			out.append(VoxelShape.cube(p + UP * 0.09 * cos(i * 0.67), 0.115, SEA[absi(i) % 4], 0.18))
	var s: Dictionary = c.sheet
	if s.is_empty():
		return
	var foot: Vector3 = s.at
	var r := float(s.r)
	match c.spec.form:
		"wall":
			var facing := Hand.facing(foot + UP * 1.0, way)
			_sheet(out, facing, float(c.cfg.wall_m) * 2.0, 1.82, s, t)
			for i in [-1, 1]:
				facing.origin = foot + UP * 1.2 + way.cross(UP) * i * 1.90 - way * 0.16
				Hand.far_cubes(out, facing, 0.60, 0.45)
		"raise":
			for i in 4:
				var d := way.rotated(UP, TAU * i / 4 + t * 1.25)
				for k in 20:
					var u := k / 19.0
					var p := foot + UP * (u * 2.0) + d * (0.09 + u * u * 0.22)
					out.append(VoxelShape.cube(p, 0.19, SEA[(i + k) % 4], 0.24, 1.0, 1.0))
					var spray := foot + UP * (1.94 + 0.49 * sin(PI * u) - 1.65 * u * u) + d * (0.28 + 1.44 * u)
					out.append(VoxelShape.cube(spray, 0.115, SPARK if float(s.charge) > 0.0 and k % 6 == 0 else SEA[3], 0.5))
			Hand.far_cubes(out, Hand.facing(foot + UP * 1.91, UP), 0.72, 0.26)
		_:
			var hidden: bool = c.spec.form == "rune"
			var frame := Hand.facing(foot + UP * (0.025 if hidden else 0.068), UP)
			_sheet(out, frame, r * 1.64, (0.21 if hidden else r * 1.27), s, t)
			if not hidden:
				Hand.far_cubes(out, Hand.facing(foot + UP * 0.25, way), 0.46, 0.4)
