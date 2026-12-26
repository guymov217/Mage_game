extends RefCounted
## A living vine turns bone-white from the tip back. The fragile amber
## knot stands clear of the two white sleeves enclosing the shins.
const UP := Vector3.UP
const ROOT := [Color("493423"), Color("706031"), Color("51934a"), Color("99bf58")]
const WHITE := [Color("4080ad"), Color("74c7e1"), Color("b1e9f3"), Color("dffbfb")]
const KNOT := [Color("8a492d"), Color("c67733"), Color("f8bb51")]


static func _stem(out: Array, a: Vector3, b: Vector3, s: float, colors: Array, glow := 0.09) -> void:
	var count := maxi(1, ceili(a.distance_to(b) / maxf(0.03, s * 0.84)))
	for i in count:
		var u := float(i) / count
		var ink: Color = colors[mini(colors.size() - 1, int(u * colors.size()))]
		out.append(VoxelShape.cube(a.lerp(b,u), s * (1.0 - 0.19 * u), ink, glow, 1.0, 0.77))


## Herringbone crystals, split like the veins in a leaf.
static func _frond(out: Array, a: Vector3, b: Vector3, side: Vector3, s: float, wet: bool) -> void:
	var colors := WHITE if wet else ROOT
	_stem(out, a, b, s, colors, 0.23)
	for i in 3:
		var foot := a.lerp(b, 0.22 + i * 0.21)
		for sign_: float in [-1.0, 1.0]:
			var end := foot + (b - a) * 0.24 + side * sign_ * s * (2.52 - i * 0.52)
			_stem(out, foot, end, s * 0.69, colors, 0.31)
			out.append(VoxelShape.cube(end, s * 0.61, colors[3], 0.45, 1.0, 1.0))


static func _knot(k: Node3D, out: Array) -> void:
	if k.done:
		return
	var u := clampf(float(k.age) / 0.19, 0.0, 1.0)
	var peg: Vector3 = k.bind_at
	var size := float(k.cast.cfg.knot_radius_m)
	# The outer ice splays away from the warm wood, leaving a clean
	# centre to aim at from either side of the fight.
	out.append(VoxelShape.cube(peg, size * 1.64, KNOT[2], 0.52))
	for i in 6:
		var arm := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
		_stem(out, peg + arm * size * 0.5 - UP * size, peg + arm * size * 0.98 + UP * size, size * 0.47, KNOT)
		_stem(out, peg + arm * size, peg + arm * size * 1.31 + UP * size * 1.32, size * 0.41, WHITE, 0.29)
	for p: VoxelPart in k.legs:
		if not is_instance_valid(p) or p.severed:
			continue
		var t := p.global_transform.orthonormalized()
		var half := minf(0.28, p.half_ext.y)
		var r := minf(0.39, maxf(p.half_ext.x, p.half_ext.z) * 1.18 + 0.05)
		_stem(out, peg, t.origin - UP * half * 0.31, 0.093, WHITE, 0.21)
		for j in 2:
			for i in ceili(24 * u):
				var h := float(i) / 24.0
				var a := TAU * (1.63 * h + j * 0.5)
				var pos := t * Vector3(cos(a) * r, (2.0 * h - 1.0) * half, sin(a) * r)
				var icy := float(k.age) - h * 0.15 >= 0.08
				out.append(VoxelShape.cube(pos, 0.09, WHITE[(i + j) % 4] if icy else ROOT[i % 4], 0.24, 1.0, 0.95))
				if icy and i % 6 == 0:
					var d := t.basis * Vector3(cos(a), 0, sin(a))
					_stem(out, pos, pos + d * 0.092 + UP * 0.145, 0.054, WHITE, 0.33)


static func _tree(c: Node3D, out: Array) -> void:
	var tree: Dictionary = c.tree
	var age := float(c.age) - float(tree.t)
	var h := float(c.cfg.tree_m) * smoothstep(0.0, float(c.cfg.rise_s), age)
	var base: Vector3 = tree.at
	var colors := WHITE if tree.wet else ROOT
	_stem(out, base, base + UP * h, float(c.cfg.branch_m) * 1.8, colors)
	for i in 10:
		var d := Vector3.RIGHT.rotated(UP, 2.4 * i)
		var p := base + UP * h * (0.23 + 0.073 * i)
		var peak := p + (UP * 0.42 + d * (0.53 - 0.036 * i)) * h
		_frond(out, p, peak, d.cross(UP), 0.132, tree.wet)


static func paint(c: Node3D, out: Array) -> void:
	if c.dest.is_finite() or c.root_left > 0.0:
		var pulse := 1.0 if c.dest.is_finite() else minf(1.0, float(c.root_left) * 3.0)
		for i in range(1, c.line.size()):
			var p: Vector3 = c.line[i]
			var side: Vector3 = (p - c.line[i - 1]).normalized().cross(UP)
			var colors := WHITE if not c.told.has("dry") and (c.line.size() - i < 7 or not c.dest.is_finite()) else ROOT
			p += UP * 0.07 + side * (sin(i * 0.42) * 0.095)
			out.append(VoxelShape.cube(p, 0.175 * pulse, colors[i % 4], 0.19, 1.0, 0.8))
			if i % 4 == 0:
				var tip := p + side * (0.21 if i % 8 == 0 else -0.21) + UP * 0.22
				_stem(out, p, tip, 0.08, colors, 0.28)
		if c.spec.form == "beam" and c.held >= 0.0:
			var tip: Vector3 = c.line[-1]
			var wrist: Vector3 = c.ev.caster.tip()
			var bend := wrist.lerp(tip, 0.55) + UP * (0.35 + 0.21 * sin(c.age * 7.0))
			_stem(out, wrist, bend, 0.095, ROOT)
			_stem(out, bend, tip, 0.11, WHITE, 0.37)
	if not c.trap.is_empty():
		var bud: Vector3 = c.trap.at
		for i in 5:
			var side := Vector3.RIGHT.rotated(UP, TAU * i / 5.0)
			_frond(out, bud, bud + side * 0.61 + UP * 0.13, side.cross(UP), 0.065, true)
	for s: Dictionary in c.patch:
		if s.kind == "ridge":
			var side: Vector3 = c.flat_aim().cross(UP)
			_frond(out, s.at, s.at + UP * 0.39, side, 0.087, s.wet)
			continue
		var u := clampf((float(c.age) - float(s.t)) / float(s.life), 0.0, 1.0)
		for i in 10:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 10.0)
			var base: Vector3 = s.at + d * float(s.r) * (0.75 - u * 0.56)
			_frond(out, base, base + (UP * 0.91 - d * 0.38) * sin(PI * u), d.cross(UP), 0.095, s.wet)
	for s: Dictionary in c.posts:
		var side: Vector3 = c.flat_aim().cross(UP)
		var h := smoothstep(0.0, float(c.cfg.rise_s), float(c.age) - float(s.t))
		var angle := 1.0 if int(s.i) % 2 == 0 else -1.0
		var v := side * 0.37 * angle
		_frond(out, s.at, s.at + (UP * 1.42 + v) * h, side, 0.135, s.wet)
		_frond(out, s.at, s.at + (UP * 0.74 - v) * h, side, 0.108, s.wet)
	if not c.tree.is_empty():
		_tree(c, out)
	for k: Node3D in c.knots:
		_knot(k, out)
	for lash: Dictionary in c.lashes:
		_stem(out, lash.a, lash.b, 0.12, WHITE if lash.wet else ROOT, 0.32)
	if c.coat > 0.0 and is_instance_valid(c.source) and is_instance_valid(c.source.torso):
		var t: Transform3D = c.source.torso.global_transform
		for i in 12:
			var d := Vector3.RIGHT.rotated(UP, TAU * i / 12.0)
			var base := t * (d * 0.24 - UP * 0.21)
			_stem(out, base, t * (d * 0.33 + UP * 0.19), 0.12, ROOT)
			_frond(out, base, t * (d * 0.42 + UP * 0.34), d.cross(UP), 0.064, true)
