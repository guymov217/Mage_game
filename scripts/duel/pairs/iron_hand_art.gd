extends RefCounted
## Four articulated fingers and a crossed thumb. The palm is hollow
## so the iron held inside is still visible from either side.
const UP := Vector3.UP
const VIOLET := Color("a25cff")
const PEARL := Color("fff2fc")
const NIGHT := Color("522293")
const IRIS := Color("ec9bff")


static func palm(out: Array, at: Vector3, d: Vector3, width: float, close: float, roll := 0.0) -> void:
	var r := (d.cross(UP).normalized() if absf(d.y) < 0.97 else Vector3.RIGHT).rotated(d, roll)
	var u := r.cross(d).normalized()
	for j in 4:
		var x := (j - 1.5) * 0.23
		var p := at + (r * x - d * 0.37 - u * 0.32) * width
		out.append(VoxelShape.cube(p - d * width * 0.17, width * 0.24, NIGHT, 0.38))
		for k in 7:
			var bend := pow(k / 6.0, 1.5) * close * 2.72
			p += (d * cos(bend) + u * sin(bend)) * width * (0.206 - absf(x) * 0.077)
			var col := PEARL if k == 6 else (IRIS if k in [1, 4] else VIOLET)
			out.append(VoxelShape.cube(p, width * (0.19 if k > 2 else 0.231), col, 0.66 if k < 6 else 1.34))
	var thumb := at - (r * 0.49 + d * 0.45 + u * 0.17) * width
	for k in 5:
		var a := close * k * 0.43
		thumb += (u * cos(a) + r * sin(a) + d * 0.44) * width * 0.19
		out.append(VoxelShape.cube(thumb, width * 0.22, PEARL if k == 4 else VIOLET, 0.8))


static func tether(out: Array, a: Vector3, b: Vector3, shade: Color, now: float, curl: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.075), 4, 74)
	var axis := a.direction_to(b)
	var r := axis.cross(UP).normalized()
	var up := r.cross(axis)
	for i in n:
		var t := i / float(n)
		var angle := t * 8.4 - now * 7.7
		var at := a.lerp(b, t) + (r * sin(angle) + up * cos(angle)) * sin(t * PI) * curl
		var hot := fposmod(t * 2.5 - now * 3.5, 1.0) < 0.2
		out.append(VoxelShape.cube(at, 0.069 if hot else 0.044, PEARL if hot else shade, 1.15 if hot else 0.61))
