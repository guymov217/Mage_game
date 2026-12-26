extends RefCounted
## A white-blue, fluted spike growing out of a pair of amber measuring
## jaws. The jaws spread as it grows, even in the absence of colour.
const AMBER := Color("ff9948")
const ICE := Color("4dbeed")
const SNOW := Color("d5f9ff")
const DEEP := Color("2879ab")
const SILK := Color("b88371")
const UP := Vector3.UP


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [AMBER, ICE, SNOW], "cold": [DEEP, ICE], "fill": 0.12,
		"size": 0.052, "emit": 0.58, "climb_s": 0.12, "burn_s": 0.24, "linger_s": 0.72, "top": 0.71}


static func spike(out: Array, a: Vector3, b: Vector3, size: float, age: float) -> void:
	var length := a.distance_to(b)
	if length <= 0.027:
		return
	var d := a.direction_to(b)
	var x := d.cross(UP).normalized() if absf(d.y) < 0.98 else Vector3.RIGHT
	var n := clampi(ceili(length / (0.056 * size)), 4, 76)
	for i in n:
		var u := float(i) / n
		var p := a.lerp(b, u)
		var s := size * (0.092 - 0.059 * u)
		out.append(VoxelShape.cube(p, s, SNOW if u > 0.73 else ICE, 0.58, 1.0, 0.97))
		if u < 0.78:
			for j in 3:
				var v := x.rotated(d, TAU * j / 3.0 + 0.27)
				var at := p + v * (s * 0.65)
				out.append(VoxelShape.cube(at, s * 0.62, DEEP if j == 1 else SNOW, 0.33, 1.0, 0.94))
	for i in 2:
		var sign_ := 1.0 if i == 0 else -1.0
		var base := a.lerp(b, 0.11 + i * 0.39)
		for j in range(-4, 5):
			var off := x.rotated(d, sign_ * PI * 0.5 + j * 0.29 + age * 0.72)
			out.append(VoxelShape.cube(base + off * (0.091 * size), 0.048 * size, AMBER, 0.91))
		for j in 5:
			var p := base + x * (sign_ * 0.026 * j) - d * (0.024 * j)
			out.append(VoxelShape.cube(p, 0.042 * size, AMBER, 0.63))


static func _pins(c: Node, out: Array) -> void:
	for pin: Variant in c.pins.values():
		for link: Dictionary in pin.links:
			var at: Vector3 = link.at
			var anchor: Vector3 = link.anchor
			var d := at.direction_to(anchor)
			spike(out, at - d * 0.26, anchor, 1.14, 0.0)
			# Fabric pulls into a tent at the shank. Loose threads redden
			# and stretch just before the cloth tears away from the body.
			var strain := clampf(float(pin.strain) / float(c.cfg.tear_s), 0.0, 1.0)
			var side := d.cross(UP).normalized() if absf(d.y) < 0.95 else Vector3.RIGHT
			var cloth := SILK.lerp(AMBER, strain)
			if is_instance_valid(link.p) and link.surf.live():
				cloth = (link.surf.cell_colour(link.cell) as Color).lerp(AMBER, strain)
			for i in 6:
				var v := side.rotated(d, TAU * i / 6.0)
				var hem := at + v * (0.14 + 0.08 * strain)
				var end := at.lerp(anchor, 0.2 + 0.38 * strain)
				for j in 5:
					out.append(VoxelShape.cube(hem.lerp(end, j / 5.0), 0.043 - j * 0.004, cloth, 0.18))


static func _panel(c: Node, row: Dictionary, out: Array) -> void:
	var s: Vector3 = row.size
	var foot: Vector3 = row.base
	var w := float(row.scale)
	if row.post:
		spike(out, foot, foot + UP * s.y, w * 1.62, 0.0)
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 12.0)
			var toe := foot + d * (float(c.cfg.spire_m) * w * 0.47)
			spike(out, foot, toe + UP * 0.095, w * 0.57, 0.0)
			spike(out, toe, toe + (UP + d * 0.33) * (w * 0.31), w * 0.49, 0.0)
		return
	var across: Vector3 = row.body.global_basis.x
	var d: Vector3 = row.body.global_basis.z
	for i in 5:
		var centre := foot + across * s.x * (i / 4.0 - 0.5)
		var n := maxi(4, ceili(s.y / 0.14))
		for j in n:
			var p := centre + UP * (j + 0.5) * s.y / n
			var span := 0.5 * maxf(0.0, s.z - 0.136)
			out.append(VoxelShape.cube(p + d * span, 0.142, ICE if (i + j) % 4 else SNOW, 0.32, 1.0, 0.88))
			if span > 0.01:
				out.append(VoxelShape.cube(p - d * span, 0.142, DEEP if i % 2 else ICE, 0.21, 1.0, 0.91))
		spike(out, centre + UP * s.y, centre + UP * (s.y + w * (0.24 if i % 2 else 0.11)), w * 0.53, 0.0)


static func paint(c: Node, out: Array) -> void:
	_pins(c, out)
	for t: Dictionary in c.tips:
		var u := clampf((float(c.age) - float(t.born)) / 0.26, 0.0, 1.0)
		spike(out, (t.a as Vector3).lerp(t.b, u), t.b, float(t.size), u)
	for row: Dictionary in c.bank.panels:
		_panel(c, row, out)
	if not c.lance.is_empty():
		spike(out, c.lance.a, c.lance.b, c.lance.size, c.age)
	if c.origin.is_finite():
		for i in 26:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 26.0)
			var b: Vector3 = c.origin + d * c.front
			spike(out, b - d * minf(0.93, float(c.front)), b, c.scale_at(c.front), c.age)
	if not c.trap.is_empty():
		for i in 11:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 11.0)
			var at: Vector3 = c.trap.at + d * float(c.trap.r) * (0.42 if i % 2 else 0.74)
			spike(out, at, at + (UP - d) * (0.13 + (i % 3) * 0.07), 0.78, c.age)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for i in 32:
			var y := lerpf(-0.87, 0.91, i / 32.0)
			var d := Vector3(sqrt(1.0 - y * y), y, 0.0).rotated(UP, i * 2.41 + float(c.age) * 0.78)
			var tip: Vector3 = c.source.torso.global_position + d * c.shell_radius()
			spike(out, tip - d * float(c.shell) * 0.19, tip, maxf(0.43, float(c.shell) * 0.64), c.age)
