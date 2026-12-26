extends RefCounted
## A white cutting filament inside a flattened blue jet. The pressure drops
## away behind the tip in paired fins. A short groove stays on the struck stone.
const BLUE := Color("0875e9")
const DEEP := Color("143481")
const CREST := Color("44cbff")
const FOAM := Color("e2feff")
const CHIP := [Color("584f59"), Color("948e95"), Color("d9d3cc")]
const WOOD := [Color("67452e"), Color("cb8546"), Color("ffdc82")]
const UP := Vector3.UP


static func flying(t: float, _speed: float, turn: float, state: Dictionary) -> Array:
	var out := []
	var e := UP.rotated(Vector3.FORWARD, turn)
	for i in 22:
		var u := i / 21.0
		var at := Vector3.BACK * (u * 1.37 - 0.19)
		var w := (1.0 - u * u) * 0.087
		var c := CREST if state.ice else BLUE
		out.append(VoxelShape.cube(at, w, c, 0.83, 1.0, 1.0))
		var span := minf(1.0, u * 6.0) * (1.0 - u)
		out.append(VoxelShape.cube(at + e * w * 0.67, w * 0.52, FOAM, 1.28))
		for sign_: float in [-1.0, 1.0]:
			var tip := at + e * sign_ * (0.15 * span + u * u * 0.14)
			out.append(VoxelShape.cube(tip, w * 0.71, CREST, 0.76))
			if i % 3 == 1:
				var kick := Vector3.RIGHT.rotated(Vector3.FORWARD, turn) * sin(t * 9.4 + i * 2.1)
				out.append(VoxelShape.cube(tip + kick * 0.09, w * 0.43, FOAM, 0.54))
	return out


static func _jet(out: Array, a: Vector3, b: Vector3, t: float, width: float) -> void:
	var d := a.direction_to(b)
	var side := d.cross(UP).normalized() if absf(d.y) < 0.95 else Vector3.RIGHT
	var n := clampi(ceili(a.distance_to(b) / maxf(0.05, width * 0.81)), 2, 266)
	for i in n:
		var u := (i + fposmod(t * 32.0, 1.0)) / n
		var p := a.lerp(b, u)
		out.append(VoxelShape.cube(p, width, BLUE if i % 4 else CREST, 0.63, 1.0, 0.92))
		out.append(VoxelShape.cube(p + side * width * 0.66, width * 0.56, FOAM, 1.08))
		if i % 3 == 1:
			var rim := side.rotated(d, u * TAU * 2.0 - t * 5.3) * width * 1.18
			out.append(VoxelShape.cube(p + rim, width * 0.58, CREST, 0.63))


static func _valve(out: Array, at: Vector3, d: Vector3, t: float) -> void:
	var side := d.cross(UP).normalized() if absf(d.y) < 0.87 else Vector3.RIGHT
	for i in 4:
		var v := side.rotated(d, TAU * i / 4.0 + t * 1.3)
		for j in 6:
			var u := j / 5.0
			var tooth := v.rotated(d, 0.34 * u) * (0.269 - u * 0.16)
			var p := at + tooth - d * (0.42 - 0.45 * u)
			out.append(VoxelShape.cube(p, 0.106, DEEP if j < 3 else BLUE, 0.38, 1.0, 0.84))
			out.append(VoxelShape.cube(p + tooth * 0.32, 0.057, FOAM if j == 5 else CREST, 0.82))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	for jet: Dictionary in c.jets:
		_jet(out, jet.a, jet.b, t, 0.078)
	if not c.saw.is_empty():
		var a: Vector3 = c.saw.from
		var b: Vector3 = c.saw.to
		var start := a.move_toward(b, minf(0.95, a.distance_to(b) * 0.21))
		_jet(out, start, b, t, 0.083)
		if not c.focus.is_empty():
			var n: Vector3 = c.focus.normal
			var axis := n.cross(UP).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
			var k := clampf(float(c.focus.time) / Tuning.f("blades.beam_full_depth_s"), 0.0, 1.0)
			for sign_: float in [-1.0, 1.0]:
				var spark := b + n * 0.046 + axis * sign_ * (0.28 - k * 0.24)
				out.append(VoxelShape.cube(spark, 0.082, FOAM, 1.24))
				out.append(VoxelShape.cube(spark + UP * 0.03, 0.076, CREST, 0.72))
	for scar: Dictionary in c.scars:
		if not is_instance_valid(scar.b) or scar.b.broken:
			continue
		var n: Vector3 = scar.b.global_basis * scar.normal
		var axis := n.cross(UP).normalized() if absf(n.y) < 0.9 else Vector3.RIGHT
		var at: Vector3 = scar.b.to_global(scar.local) + n * 0.018
		var colors := CHIP if scar.hard else WOOD
		var k := clampf((t - float(scar.born)) * 9.0, 0.0, 1.0)
		var fade := clampf((float(scar.end) - t) * 3.0, 0.0, 1.0)
		for i in range(-7, 8):
			var u := i / 7.0
			var v := at + axis * float(c.cfg.scar_half_m) * u * k
			out.append(VoxelShape.cube(v, 0.046 * fade, colors[0], 0.0))
			out.append(VoxelShape.cube(v + n * 0.017 + axis.cross(n) * 0.022, 0.029 * fade, colors[2], 0.03))
	for p in c.cuts:
		if not is_instance_valid(p):
			continue
		var wound: Dictionary = c.cuts[p]
		var at: Vector3 = p.to_global(wound.local) + p.global_basis * wound.d * 0.047
		for i in 6:
			var u := fposmod(t * 1.31 + i / 6.0, 1.0)
			var v := at - UP * 0.24 * u * u + side * sin(i * 2.12) * 0.051
			out.append(VoxelShape.cube(v, 0.039 * (1.0 - u), CREST if i % 2 else BLUE, 0.43))
	for i in c.posts.size():
		var a: Vector3 = c.posts[i]
		var top := a + UP * float(c.cfg.wall_high_m)
		_jet(out, top, a, t, 0.082)
		for j in range(-3, 4):
			var u := fposmod(t * 1.43 + j * 0.231 + i * 0.157, 1.0)
			var p := top.lerp(a, u) + side * j * 0.10
			out.append(VoxelShape.cube(p, 0.08, DEEP if j % 2 else CREST, 0.42, 1.0, 1.0))
		_jet(out, top - side * 0.34, top + side * 0.34, t, 0.069)
	if c.fan.is_finite():
		var r := float(c.spec.radius_m) * minf(1.0, t / float(c.cfg.ring_s))
		for i in 20:
			var way := d.rotated(UP, TAU * i / 20.0)
			var left := way.cross(UP)
			var edge: Vector3 = c.fan + way * r
			_jet(out, edge - left * r * 0.18, edge + left * r * 0.18, t, 0.076)
			_jet(out, edge - (way + left * 0.32) * minf(r, 0.46), edge, t, 0.055)
	if c.hunt.is_finite():
		var up := clampf(t / float(c.cfg.hunt_s), 0.0, 1.0)
		var head: Vector3 = c.hunt + UP * (0.11 + up * float(c.cfg.rise_m))
		_valve(out, head, d.rotated(UP, t * 3.6), t)
		for i in range(-1, 2):
			_jet(out, c.hunt + side * i * 0.18, head, t, 0.088)
	if not c.trap.is_empty():
		var centre: Vector3 = c.trap.at + UP * 0.087
		for i in 4:
			var way := d.rotated(UP, TAU * i / 4.0)
			var corner := centre + way * float(c.trap.r) * 0.61
			_valve(out, corner, -way, t * 0.56)
			_jet(out, corner, centre, t, 0.064)
		for i in range(-2, 3):
			out.append(VoxelShape.cube(centre + side * i * 0.076, 0.089, FOAM if i == 0 else DEEP, 0.71))
	if c.coat > 0.0 and is_instance_valid(c.source):
		for arm: String in ["forearmL", "forearmR"]:
			var sleeve: VoxelPart = c.source.by_name.get(arm)
			if is_instance_valid(sleeve) and not sleeve.severed:
				_valve(out, sleeve.global_position + sleeve.global_basis.y * 0.12, sleeve.global_basis.y, t)
