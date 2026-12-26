extends RefCounted
## A warm brass escapement in lilac crystal. The gold edge tilts out
## to bite, then turns edge-on and silver for the safe return.
const SILK := Color("e6d8ff")
const WHITE := Color("ffffeb")
const GOLD := Color("ffeb86")
const BRASS := Color("bb672a")
const VIOLET := Color("8452d7")
const DARK := Color("4a3666")
const UP := Vector3.UP


static func _hub(out: Array, a: Vector3, side: Vector3, r: float, t: float, sharp: bool) -> void:
	var normal := side.cross(UP)
	var light := GOLD if sharp else SILK
	for i in 32:
		var phi := TAU * i / 32.0 + t
		var d := side * cos(phi) + UP * sin(phi)
		out.append(VoxelShape.cube(a + d * r, r * 0.25, SILK if i % 3 else VIOLET, 1.12))
		if i % 3 == 0:
			out.append(VoxelShape.cube(a + d * r * 1.19, r * 0.23, BRASS, 0.41))
		var v := normal * sin(phi) + d * cos(phi)
		out.append(VoxelShape.cube(a + v * r * 0.79, r * 0.24, light if i % 2 else VIOLET, 0.77))
	for i in 13:
		var y := i / 6.0 - 1.0
		var d := normal.rotated(UP, i * 2.4 - t * 1.17)
		var p := a + (d * sqrt(maxf(0.0, 1.0 - y * y)) + UP * y) * r * 0.31
		out.append(VoxelShape.cube(p, r * 0.42, light.lerp(WHITE, 0.42), 1.38))


static func _axe(out: Array, m: Dictionary, t: float) -> void:
	var frame: Dictionary = m.frame
	var at: Vector3 = frame.at
	var edge: Vector3 = frame.tangent
	var down: Vector3 = frame.radial
	var flat := edge.cross(down).normalized()
	var bite: bool = frame.cutting
	var scale := float(m.scale)
	var width := scale * (0.338 if bite else 0.267)
	var turn := 0.14 if bite else 1.14
	var e := edge.rotated(down, turn)
	var glint := pow(maxf(0.0, sin(t * 8.2)), 4.0)
	for i in range(-9, 10):
		var u := i / 9.0
		var mid := 1.0 - u * u
		var q := at + e * u * width + down * scale * (0.18 * mid - 0.098)
		var gold := GOLD.lerp(WHITE, glint)
		var c := DARK if m.dull else (gold if bite else SILK)
		out.append(VoxelShape.cube(q, scale * 0.057, c, 1.72 if bite else 0.33))
		if mid > 0.16:
			out.append(VoxelShape.cube(q - down * 0.054 * scale, scale * 0.059, BRASS if bite else VIOLET, 0.59))
		if mid > 0.51:
			out.append(VoxelShape.cube(q - down * 0.11 * scale, scale * 0.056, WHITE if bite else DARK, 0.82 if bite else 0.12))
		if bite and i % 3 == 0:
			out.append(VoxelShape.cube(q + flat * 0.068 * scale, scale * 0.024, WHITE, 1.9))
	# A slotted gold socket. Only pinpricks of light betray the thread.
	for i in 5:
		out.append(VoxelShape.cube(at - down * (0.074 + i * 0.039) * scale, 0.066 * scale, BRASS if i % 2 else GOLD, 0.71))
	for i in 7:
		var u := fposmod(t * 0.49 + i / 7.0, 1.0)
		out.append(VoxelShape.cube(at.lerp(m.at, u), 0.023 * scale, SILK, 0.76 if bite else 0.16))
	if bite:
		for j in 10:
			var u := j / 10.0
			var wake := at - edge * u * scale * 0.39 + UP * u * u * scale * 0.097
			out.append(VoxelShape.cube(wake, 0.048 * scale * (1.0 - u), GOLD, 1.41))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	for m: Dictionary in c.pivots:
		if m.spent:
			continue
		var flying: bool = m.mode in ["sail", "spread"]
		_hub(out, m.at, m.side, float(c.cfg.orb_m) * sqrt(float(m.scale)), t, m.frame.cutting and not flying)
		if flying:
			for i in 6:
				var v := fposmod(i / 6.0 + t * 3.8, 1.0)
				var p: Vector3 = m.at - flat * (0.12 + v * 0.32) + m.side * sin(v * 7.6) * 0.063
				out.append(VoxelShape.cube(p, 0.085 * (1.0 - v), SILK if i % 2 else GOLD, 1.26))
		else:
			_axe(out, m, t)
	if not c.ray.is_empty() and not c.pivots.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.pivots.front().at
		var n := clampi(ceili(a.distance_to(b) / 0.074), 1, 236)
		for i in n:
			var q := a.lerp(b, float(i) / n)
			out.append(VoxelShape.cube(q, 0.078 if i % 4 == 0 else 0.053, WHITE if i % 4 == 0 else VIOLET, 1.31))
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at + UP * 0.058
		var side := flat.cross(UP)
		for i in range(-10, 11):
			var u := i / 10.0
			var q := at + side * u * float(c.trap.r) * 0.69
			var l := 3 if i % 5 == 0 else 1
			for j in range(-l, l + 1):
				out.append(VoxelShape.cube(q + flat * j * 0.054, 0.071, GOLD if l == 3 else VIOLET, 0.79))
		var angle := TAU * t / Tuning.f("combo.pendulum.period_s")
		var cursor := at + side * sin(angle) * 0.69
		out.append(VoxelShape.cube(cursor + UP * 0.065, 0.112, WHITE, 1.55))
	for e: Dictionary in c.dropped:
		var u := clampf((float(e.end) - t) / float(c.cfg.dim_s), 0.05, 1.0)
		_hub(out, e.at, flat.cross(UP), float(c.cfg.orb_m) * u, t, false)


static func glows(c: Node) -> Array:
	var out := []
	for m: Dictionary in c.pivots:
		if not m.spent:
			out.append({"at": m.at, "c": GOLD if m.frame.cutting else SILK, "r": 1.61, "e": 1.03 if m.dull else 1.72})
	return out
