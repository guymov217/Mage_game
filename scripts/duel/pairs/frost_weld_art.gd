extends RefCounted
## A shuttle with trailing threads. The same pale threads draw tight
## towards a star-shaped seam only when real cloth meets real stone.
const UP := Vector3.UP
const SILK := Color("dabaff")
const WHITE := Color("f1fcff")
const ICE := Color("50ecff")
const BLUE := Color("2c83bb")
const SHARD := [ICE, WHITE, BLUE, Color("a8edff")]


static func dust() -> Dictionary:
	return {"kind":"plaster", "colors":[WHITE, SILK], "cold":[ICE, BLUE], "emit":0.73,
		"fill":0.21, "run_m":-0.12, "sheen":0.87, "size":0.055, "climb_s":0.18, "burn_s":0.36, "linger_s":0.69}


static func arrow(t: float, speed: float) -> Array:
	var out := []
	for i in 14:
		var u := i / 14.0
		for j in 3:
			var axis := Vector3.RIGHT.rotated(Vector3.FORWARD, j * TAU / 3.0 + t * 3.4)
			var point := Vector3.BACK * (u * 1.06 - 0.43) + axis * minf(u * 0.28, (1.0 - u) * 0.8)
			out.append(VoxelShape.cube(point, 0.104, SHARD[(i + j) % 4], 0.68, 1.0, 0.99))
	for side: float in [-1.0, 1.0]:
		for i in 22:
			var u := i / 22.0
			var p := Vector3(side * (0.07 + u * 0.14), sin(u * 6.4 - t * 23.0) * 0.085, 0.57 + u * minf(1.75, speed * t))
			out.append(VoxelShape.cube(p, 0.085 - u * 0.055, SILK if i % 4 else WHITE, 1.02))
	return out


static func _seam(out: Array, at: Vector3, normal: Vector3, t: float) -> void:
	var axis := normal.cross(UP if absf(normal.y) < 0.89 else Vector3.RIGHT).normalized()
	for j in 8:
		var dir := axis.rotated(normal, TAU * j / 8.0)
		for i in (8 if j % 2 == 0 else 5):
			var at_ := at + normal * 0.06 + dir * i * 0.069
			var hot := sin(t * 9.4 - i * 0.62) > 0.21
			out.append(VoxelShape.cube(at_, 0.103 - 0.005 * i, WHITE if hot else ICE, 1.06, 1.0, 0.97))
			if i in [3, 4]:
				for k: float in [-1.0, 1.0]:
					var p := at_ + dir.rotated(normal, k * 1.08) * 0.075
					out.append(VoxelShape.cube(p, 0.071, SILK, 0.82))


static func _thread(out: Array, a: Vector3, b: Vector3, colour: Color) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.065), 3, 195)
	for i in n:
		out.append(VoxelShape.cube(a.lerp(b, float(i) / n), 0.076, WHITE if i % 4 == 0 else colour, 0.94))


static func _lace(out: Array, centre: Vector3, t: float) -> void:
	for j in 44:
		var u := float(j) / 44.0
		var ray := Vector3.RIGHT.rotated(UP, TAU * u + t * 1.7)
		var off := UP * (0.37 + 0.14 * sin(u * TAU * 2.0))
		out.append(VoxelShape.cube(centre + ray * 0.54 + off, 0.079, WHITE if j % 4 == 0 else SILK, 1.16))
	for j in 33:
		var fall := fposmod(j * 0.23 + t * 0.94, 1.0)
		var ray := Vector3.RIGHT.rotated(UP, j * 2.39)
		var p := centre + ray * (0.24 + 0.16 * fall) - UP * (0.18 + fall * 1.39)
		out.append(VoxelShape.cube(p, 0.071 - 0.049 * fall, SHARD[j % 4], 0.61))


static func _shelf(out: Array, centre: Vector3, frame: Basis, w: float, d: float, t: float, growing: bool) -> void:
	var columns := ceili(w / 0.123)
	var rows := ceili(d / 0.123)
	for i in columns:
		var x := w * ((i + 0.5) / columns - 0.5)
		var front := centre + frame * Vector3(x, -0.11, d * 0.5)
		var pulse := 0.5 + 0.5 * sin(i * 1.34 - t * 6.4)
		var count := 2 + int(6 * pulse) if growing else 2 + (i * 7) % 5
		for j in count:
			var off := UP * (j * 0.099 if growing else -j * 0.099)
			out.append(VoxelShape.cube(front + off, 0.156 - 0.011 * j, WHITE if j == count - 1 else ICE, 0.71, 1.0, 0.99))
		if growing:
			continue
		for j in rows:
			var z := d * ((j + 0.5) / rows - 0.5)
			var p := centre + frame * Vector3(x, -0.088, z)
			out.append(VoxelShape.cube(p, 0.153, SHARD[(i * 7 + j * 11) % 4], 0.21, 1.0, 1.0))
		if i % 2 == 0:
			out.append(VoxelShape.cube(front - UP * 0.29, 0.087, SILK, 0.83))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var forward: Vector3 = c.flat_aim()
	var side := forward.cross(UP)
	if c.base.is_finite():
		_shelf(out, c.base + UP * 0.21, Basis.looking_at(forward, UP), float(c.cfg.wall_span_m), 0.04, t, true)
	if c.shelf != null:
		_shelf(out, c.shelf.top, c.shelf.frame, c.shelf.size.x, c.shelf.size.z, t, false)
		if c.shelf.anchor.is_finite():
			_seam(out, c.shelf.anchor, Vector3.DOWN if c.shelf.role == "rising" else c.shelf.frame.z, t)
	for a in c.lifted:
		if not is_instance_valid(a.f) or a.done:
			continue
		var centre: Vector3 = a.f.torso.global_position
		_lace(out, centre, t)
		if a.cell >= 0 and a.sheet.live():
			_seam(out, a.at, a.normal, t)
			var tip: Vector3 = a.sheet.cell_world(a.cell).origin
			_thread(out, tip, a.at, WHITE)
			_thread(out, centre, tip, SILK)
	for q: Dictionary in c.loose:
		var p: Vector3 = q.at
		if q.stick and p.distance_to(q.goal) < 0.19:
			_seam(out, q.goal, Vector3.DOWN, t)
		for i in 8:
			var d := side.rotated(UP, TAU * i / 8.0 + t * 2.2)
			out.append(VoxelShape.cube(p + d * 0.18, 0.081, ICE if i % 2 else SILK, 0.83))
	if not c.stream_at.is_empty():
		var a: Vector3 = c.stream_at.from
		var b: Vector3 = c.stream_at.to
		_thread(out, a, b, ICE)
		for i in 11:
			var u := fposmod(i / 11.0 + t * 1.68, 1.0)
			var from := a.lerp(b, u)
			var curl := side.rotated(c.stream_at.dir, t * 7.0 + i * 2.4)
			_thread(out, from + curl * 0.14, from + (c.stream_at.dir as Vector3) * 0.26, SILK)
	if c.pulse.is_finite() and t < 0.44:
		for i in 17:
			var a := (i - 8) * deg_to_rad(float(c.cfg.fan_deg)) / 8.0 if c.spec.form == "burst" else i * TAU / 17.0
			var dir := forward.rotated(UP, a)
			var p: Vector3 = c.pulse + dir * t * 7.2
			_thread(out, p, p + UP * (0.36 + 0.25 * sin(i * 1.21)) + dir * 0.22, SHARD[i % 4])
	if not c.trap.is_empty():
		for i in 8:
			var ray := side.rotated(UP, i * TAU / 8.0)
			var p: Vector3 = c.trap.at + UP * 0.08
			_thread(out, p + ray * c.trap.r, p + UP * (0.15 + 0.25 * sin(t * 3.0 + i)), ICE if i % 2 else SILK)
