extends RefCounted
## Hollow blue glass with two bevels. A bright ember slides between
## its closed ends and doubles back. Never draw a fork off this spell.
const UP := Vector3.UP
const WHITE := Color("f1ffff")
const CYAN := Color("46ebff")
const BLUE := Color("186fae")
const GOLD := Color("ffae10")
const CORE := Color("fff8a1")
const GLASS := [WHITE, CYAN, BLUE, Color("99faff")]


static func snap() -> Dictionary:
	# Sparse loose chips. The actual sleeve rides only the struck part.
	return {"kind": "plaster", "colors": GLASS, "fill": 0.08, "size": 0.054, "sheen": 1.0,
		"climb_s": 0.055, "burn_s": 0.12, "linger_s": 0.21}


static func _shell(out: Array, a: Vector3, b: Vector3, axis: Vector3, width: float, t: float) -> void:
	var n := clampi(ceili(a.distance_to(b) / (0.5 * width)), 5, 20)
	var spark := 0.43 + 0.24 * sin(t * 16.0)
	var thick := maxf(width * 0.41, a.distance_to(b) / n * 1.18)
	for i in n + 1:
		var u := float(i) / n
		var d := width * minf(smoothstep(0.0, 0.27, u), (1.0 - u) * 1.68)
		var p := a.lerp(b, u)
		var s := thick * (1.0 - 0.33 * u)
		out.append(VoxelShape.cube(p - axis * d, s, BLUE if i < n - 2 else CYAN, 0.21, 1.0, 1.0))
		out.append(VoxelShape.cube(p + axis * d, s, WHITE if i % 4 == 1 else CYAN, 0.46, 1.0, 1.0))
		if absf(spark - u) < 0.14:
			out.append(VoxelShape.cube(p, thick * 1.11, GOLD, 1.6))
	out.append(VoxelShape.cube(a.lerp(b, spark), thick * 1.36, CORE, 2.25))


static func dart(t: float, speed: float, k: float) -> Array:
	var out := []
	var axis := Vector3.RIGHT.rotated(Vector3.FORWARD, t * 6.4)
	_shell(out, Vector3.BACK * 0.59 * k, Vector3.FORWARD * 0.30 * k, axis, k * 0.17, t)
	for i in 11:
		var u := i / 11.0
		for sign_: float in [-1.0, 1.0]:
			var p := Vector3.BACK * (0.52 + u * minf(speed * t, 1.4)) + axis * sign_ * (0.07 + u * 0.11)
			out.append(VoxelShape.cube(p * k, k * 0.069 * (1.0 - u * 0.7), WHITE if i % 3 == 1 else BLUE, 0.26))
	return out


static func _sleeve(out: Array, p: VoxelPart, t: float) -> void:
	var ext := p.half_ext.min(Vector3.ONE * 0.51)
	var x := 0.78 * sin(t * 23.0)
	var frame := p.global_transform.orthonormalized()
	for j in 8:
		var angle := TAU * j / 8.0
		var r := Vector3(cos(angle), 0.0, sin(angle))
		for i in 7:
			var u := (i - 3) / 3.0
			if i in [0, 6] or j % 2 == 0:
				var skin := frame * (ext * (r + UP * u) + r * 0.026)
				out.append(VoxelShape.cube(skin, 0.061, CYAN if i in [0, 6] else WHITE, 0.42, 1.0, 1.0))
		var spark := frame * (ext * (r + UP * x) + r * 0.064)
		out.append(VoxelShape.cube(spark, 0.085, CORE if j % 3 == 1 else GOLD, 1.67))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var forward: Vector3 = c.flat_aim()
	var axis := forward.cross(UP)
	var i := 0
	for q: Dictionary in c.panes:
		var height := float(q.h) * smoothstep(0.0, float(c.cfg.rise_s), t)
		var foot: Vector3 = q.foot
		var top := foot + UP * height
		if c.spec.form == "wall":
			var skew := 1.0 if i % 2 == 0 else -1.0
			_shell(out, foot, top + axis * (0.20 * skew) + UP * 0.24 * skew, axis, 0.219, t + i * 0.15)
			_shell(out, foot, foot.lerp(top, 0.48) - axis * (skew * 0.33), axis, 0.128, t)
		else:
			_shell(out, foot, top, axis, 0.36, t)
			for j in 7:
				var ray := axis.rotated(UP, j * TAU / 7.0)
				var span := ray * float(q.r) * smoothstep(0.13, float(c.cfg.rise_s), t)
				_shell(out, foot + UP * height * 0.18, foot + UP * height * (0.47 + 0.14 * (j % 2)) + span, UP, 0.167, t + j)
		i += 1
	for q: Dictionary in c.pins:
		if is_instance_valid(q.p):
			_sleeve(out, q.p, t)
	if not c.sleet.is_empty():
		var a: Vector3 = c.sleet.from
		var b: Vector3 = c.sleet.to
		for j in 18:
			var u := fposmod(j / 18.0 + t * 1.75, 1.0)
			var p := a.lerp(b, u) + axis.rotated(c.sleet.dir, j * 2.4 + t * 6.0) * 0.105
			_shell(out, p, p + (c.sleet.dir as Vector3) * 0.38, axis, 0.083, t + j)
	if c.wave.is_finite():
		var u := minf(1.0, t / float(c.cfg.nova_s))
		for j in 22:
			var ray := axis.rotated(UP, j * TAU / 22.0)
			var point: Vector3 = c.wave + ray * float(c.cfg.nova_m) * u
			_shell(out, point - ray * 0.45, point + UP * (0.69 if j % 2 == 0 else 0.39), ray.cross(UP), 0.13, t)
	if not c.trap.is_empty():
		var foot: Vector3 = c.trap.at + UP * 0.047
		for j in 6:
			var ray := axis.rotated(UP, j * TAU / 6.0)
			_shell(out, foot + ray * float(c.trap.r), foot + ray * 0.13 + UP * 0.18, ray.cross(UP), 0.142, t)
	if c.coat > 0.0 and is_instance_valid(c.source):
		var torso: VoxelPart = c.source.torso
		for j in 8:
			var ray := axis.rotated(UP, j * TAU / 8.0)
			var chest := torso.global_position
			_shell(out, chest - UP * 0.32 + ray * 0.23, chest + UP * 0.23 + ray * 0.39, ray.cross(UP), 0.103, t + j)
