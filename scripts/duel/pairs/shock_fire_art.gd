extends RefCounted
## A white-hot broken ladder leading down to the heel. Copper teeth and
## crackling chevrons are deliberately unlike Fire–Shock's ball and flames.
const UP := Vector3.UP
const WHITE := Color("fffde2")
const GOLD := Color("ffcb34")
const COPPER := Color("b95824")
const COAL := Color("44202a")
const RED := Color("ed4312")
const FOG := Color("cee5f2")


static func _wire(out: Array, a: Vector3, b: Vector3, t: float, width: float, teeth: bool) -> void:
	var span := a.distance_to(b)
	if span < 0.012:
		return
	var frame := SolidPieces.basis_fwd(a.direction_to(b))
	var count := clampi(ceili(span * 4.0), 4, 72)
	var beat := floori(t * 18.0)
	var tip := a
	for i in range(1, count + 1):
		var u := float(i) / count
		var kick := sin(i * 5.29 + beat * 11.0)
		var n := frame.x * kick + frame.y * cos(beat * 9.0 - i * 2.32)
		var jolt := minf(0.15, span * 0.082) * sin(PI * u)
		var target := a.lerp(b, u) + n * jolt
		var hops := clampi(ceili(tip.distance_to(target) / maxf(0.034, width * 0.83)), 1, 16)
		for j in hops:
			var at := tip.lerp(target, float(j) / hops)
			out.append(VoxelShape.cube(at, width, GOLD if j % 4 == 0 else WHITE, 1.51))
			if teeth:
				out.append(VoxelShape.cube(at + frame.x * width * 1.35, width * 0.7, GOLD, 1.14))
		if teeth:
			out.append(VoxelShape.cube(target + frame.x * width * 0.69, width * 0.94, WHITE, 1.37))
		if i % 3 == 2:
			for j in 6:
				var barb := target + n * jolt * j * 0.44 + frame.z * j * 0.025
				out.append(VoxelShape.cube(barb, width * (0.88 - j * 0.11), GOLD, 1.08))
		tip = target


static func _flare(out: Array, at: Vector3, kind: String, t: float, u: float) -> void:
	var vapour := kind == "steam"
	var entry := kind == "ember"
	var h := 0.35 if entry else (0.71 if vapour or kind == "crown" else 1.04)
	var hot := clampf(1.0 - u * u, 0.0, 1.0)
	for i in (4 if entry else 8):
		var d := Vector3.RIGHT.rotated(UP, i * 2.4 + t * 1.5)
		var height := h * (0.79 + 0.20 * sin(i * 7.0 + t * 8.0))
		for j in 7:
			var k := j / 7.0
			var rise := u * (0.91 if vapour else 0.48) + k * minf(u * 4.0 + 0.16, 1.0)
			var p := at + UP * height * rise + d * (0.065 + 0.116 * sin(k * 4.1 + i))
			var col := WHITE if j == 0 else (GOLD if j < 3 else RED)
			var size := (0.112 if not entry else 0.076) * hot
			if vapour:
				out.append(VoxelShape.cube(p + d * u * 0.21, size * (1.06 + k), FOG, 0.67))
			else:
				out.append(VoxelShape.cube(p, size * (1.1 - 0.57 * k), col, 1.32 - k * 0.44))
		if not vapour:
			var spark := at + d * 0.38 * u + UP * (height * u + 0.46 * sin(u * 3.14))
			out.append(VoxelShape.cube(spark, 0.064 * hot, GOLD, 1.28))


## The fence has matching jaws above and below a travelling spark. An
## earthed tooth leaves a real gap in both the rails and the collision.
static func _fence(c: Node, out: Array, t: float) -> void:
	var side: Vector3 = c.flat_aim().cross(UP)
	var tall: bool = c.spec.form == "raise"
	var grow := minf(1.0, t * 6.0)
	var armed := t >= float(c.cfg.arm_s)
	for i in c.poles.size():
		var base: Vector3 = c.poles[i]
		var h := (float(c.cfg.rod_height_m) if tall else 0.94) * grow
		var top := base + UP * h
		var count := ceili(h / 0.085)
		for j in count:
			var band := j % 5 == 0
			out.append(VoxelShape.cube(base + UP * (j * 0.085 + 0.05), 0.186 if band else 0.107, COPPER if band else COAL, 0.48))
		for sign_ in [-1.0, 1.0]:
			var d: Vector3 = side * sign_
			for j in 6:
				var q := top + (d + UP) * (j * 0.046 * grow)
				out.append(VoxelShape.cube(q, 0.101, GOLD if j == 5 else COPPER, 0.82))
			if tall:
				for j in 10:
					var bend := d * (j * 0.06) + UP * (sin(j * 0.35) * 0.22 - 0.43)
					out.append(VoxelShape.cube(top + bend, 0.104, COPPER if j < 8 else GOLD, 0.62))
				_wire(out, top + d * 0.52 - UP * 0.33, top + UP * 0.66, t, 0.067, true)
		var spark := top + UP * (0.27 + 0.06 * sin(11.0 * t + i))
		out.append(VoxelShape.cube(spark, 0.135, WHITE if armed else RED, 1.28))
		if i == 0 or base.distance_to(c.poles[i-1]) > 1.25:
			continue
		var prev: Vector3 = c.poles[i-1] + UP * h
		var jaw := prev.lerp(top, 0.5) - UP * (0.43 * grow)
		_wire(out, prev + UP * 0.2, jaw, t, 0.059, false)
		_wire(out, jaw, top + UP * 0.2, t, 0.059, false)
		if armed:
			_wire(out, prev + UP * 0.19, spark, t, 0.047, false)
			out.append(VoxelShape.cube(jaw, 0.123, GOLD, 1.14))


static func _plate(c: Node, out: Array, t: float) -> void:
	var mid: Vector3 = c.trap.at + UP * 0.047
	var live: bool = t >= c.trap.arm
	# A split rectangular switch. Stepping between the contacts sends
	# current upwards. The white arrows point in towards the heel.
	for sign_ in [-1.0, 1.0]:
		var dir: Vector3 = c.flat_aim() * sign_
		var across := dir.cross(UP)
		for j in range(-7, 8):
			var centre := mid + across * j * 0.085
			for k in [3, 4, 8, 9, 10]:
				var at: Vector3 = centre + dir * k * 0.088
				out.append(VoxelShape.cube(at, 0.091, COPPER if k == 3 or k == 10 else COAL, 0.42))
			var tooth := centre + dir * (0.38 + 0.065 * absi(j)) + UP * 0.044
			out.append(VoxelShape.cube(tooth, 0.10, WHITE if live else GOLD, 1.2))
		if live:
			_wire(out, mid + dir * 0.32, mid + UP * 0.28, t, 0.046, false)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for s: Dictionary in c.strokes:
		var hot := clampf(1.0 - (t - float(s.born)) / float(c.cfg.flash_s), 0.0, 1.0)
		_wire(out, s.a, s.b, t, (0.039 + 0.065 * hot) * sqrt(float(s.k)), s.k >= 0.7)
	for s: Dictionary in c.flares:
		if is_instance_valid(s.part) and not s.part.missing and not s.part.severed:
			_flare(out, s.part.to_global(s.offset), s.kind, t, (t - float(s.born)) / float(c.cfg.flare_s))
	if not c.poles.is_empty():
		_fence(c, out, t)
	if not c.trap.is_empty():
		_plate(c, out, t)
	if not c.sunrise.is_empty():
		var start: Vector3 = c.sunrise[0]
		var reach := float(c.sunrise[1])
		var opening := float(c.sunrise[2])
		var rays := 14 if opening > 3.0 else 7
		for i in rays:
			var dir: Vector3 = c.flat_aim().rotated(UP, lerpf(-opening, opening, (i + 0.5) / rays))
			var end := start + dir * reach * minf(1.0, 0.39 + t * 5.3)
			end.y = lerpf(end.y, start.y - 0.23, 0.5 + 0.4 * sin(t * 23 + i * 6.2))
			_wire(out, start, end, t, 0.047, false)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var centre: Vector3 = c.source.torso.global_position
		for i in 6:
			var dir := Vector3.RIGHT.rotated(UP, 0.84 * t + TAU * i / 6)
			var shoulder := centre + dir * 0.41 + UP * 0.38
			var hem := centre + dir * 0.47 - UP * 0.59
			_wire(out, shoulder, hem, t * 0.61 + i, 0.044, false)
			out.append(VoxelShape.cube(shoulder, 0.137, GOLD, 1.09))
			_flare(out, hem, "ember", t, 0.39)
