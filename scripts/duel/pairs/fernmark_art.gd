extends RefCounted
## A gold rachis unfurls alternate ivory leaflets. The same silhouette
## shrinks to the moving cuts and cools to a narrow red scar.
const WHITE := Color("fffde7")
const GOLD := Color("ffdf54")
const AMBER := Color("ff9c23")
const RUST := Color("923729")
const SCAR := Color("aa2037")
const ROOT := Color("4b162a")
const UP := Vector3.UP


static func _frond(out: Array, a: Vector3, b: Vector3, side: Vector3, width: float, t: float, u: float, heat: float, density: int) -> void:
	var length := a.distance_to(b)
	if length < 0.01 or width <= 0.001:
		return
	var axis := a.direction_to(b)
	var across := side.slide(axis).normalized()
	if across.is_zero_approx():
		across = SolidPieces.basis_fwd(axis).x
	var gold := SCAR.lerp(GOLD, heat)
	var shine := SCAR.lerp(WHITE, heat)
	var mid := ROOT.lerp(AMBER, heat)
	var steps := clampi(ceili(length / width), 5, 46)
	for i in range(steps + 1):
		var s := float(i) / steps
		if s > u:
			break
		var q := a.lerp(b, s) + across * length * 0.045 * sin(PI * s * 2.0)
		var flash := pow(maxf(0.0, cos(t * 14.0 - s * 7.0)), 4.0)
		out.append(VoxelShape.cube(q, width * (1.25 - s * 0.28), gold.lerp(shine, flash), heat * (1.1 + flash)))
		if i % density or i == 0 or s > 0.93:
			continue
		var sign_ := 1.0 if (i / density) % 2 else -1.0
		var reach := minf(0.28, u - s) * (1.0 - s * 0.7) * length
		var leaves := clampi(ceili(reach / width), 1, 8)
		for j in range(1, leaves + 1):
			var z := float(j) / leaves
			var end := q + (axis * (0.57 + z * 0.18) + across * sign_ * (1.0 - 0.26 * z)) * reach * z
			var c := mid.lerp(shine, z)
			out.append(VoxelShape.cube(end, width * (1.08 - 0.56 * z), c, heat * (0.52 + z)))
			if j == leaves - 1 and leaves >= 4:
				out.append(VoxelShape.cube(end + axis * width, width * 0.48, shine, 1.55 * heat))


static func _flash(out: Array, s: Dictionary, t: float, life: float) -> void:
	var a: Vector3 = s.a
	var b: Vector3 = s.b
	var n := clampi(ceili(a.distance_to(b) * 3.4), 2, 62)
	var frame := SolidPieces.basis_fwd(a.direction_to(b)) if not a.is_equal_approx(b) else Basis.IDENTITY
	var prior := a
	var seed := floorf(t * 22.0)
	var w := (0.034 + 0.031 * sqrt(float(s.k))) * (0.42 + 0.58 * life)
	for i in range(1, n + 1):
		var u := float(i) / n
		var d := frame.x * sin(i * 7.9 + seed) + frame.y * cos(i * 3.51 - seed)
		var p := a.lerp(b, u) + d * sin(PI * u) * 0.12
		var steps := clampi(ceili(prior.distance_to(p) / w), 1, 18)
		for j in steps:
			out.append(VoxelShape.cube(prior.lerp(p, float(j) / steps), w * 1.18, GOLD if j % 4 else WHITE, 1.25 + life))
		if i % 4 == 2:
			_frond(out, p, p + d * 0.24 + frame.z * 0.24, frame.x, w * 0.66, t, life, 1.0, 2)
		prior = p


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var side := flat.cross(UP)
	for s: Dictionary in c.strokes:
		_flash(out, s, t, 1.0 - (t - float(s.born)) / float(c.cfg.flash_s))
	for v: Dictionary in c.veins:
		if not v.root.holds() or not v.tip.holds():
			continue
		var a: Vector3 = v.root.at() + v.root.out() * 0.043
		var b: Vector3 = v.tip.at() + v.tip.out() * 0.043
		if a.distance_to(b) > float(c.cfg.shear_m):
			continue
		var elapsed: float = t - v.born
		var u := clampf(elapsed / maxf(0.01, float(v.due) - float(v.born)), 0.09, 1.0)
		var heat := clampf(1.35 - elapsed * 2.05, 0.0, 1.0)
		var fade := clampf((float(c.cfg.scar_s) - elapsed) / 0.24, 0.0, 1.0)
		var axis: Vector3 = v.root.out().cross(a.direction_to(b))
		_frond(out, a, b, axis, (0.015 + heat * 0.011) * fade, t, u, heat, 2)
		if u < 1.0:
			out.append(VoxelShape.cube(a.lerp(b, u), 0.045, WHITE, 2.25))
	var grow := clampf(t / float(c.cfg.arm_s), 0.09, 1.0)
	for i in c.poles.size():
		var base: Vector3 = c.poles[i]
		var rod: bool = c.spec.form == "raise"
		var height := float(c.cfg.rod_height_m) if rod else (1.62 if i % 2 else 1.36)
		var crown := base + UP * height + side * (0.08 * sin(t * 4.1 + i))
		_frond(out, base, crown, side, 0.099 if rod else 0.075, t, grow, 0.94, 2)
		for j in 2:
			var d := (side if j else -side) + UP * (0.9 + 0.14 * sin(t * 3.1 + i))
			if rod:
				d = d.rotated(UP, t * 2.5)
			_frond(out, base + UP * height * 0.24 * grow, base + (UP + d * 0.49) * height * 0.74, side, 0.053, t, grow, 0.88, 3)
		if i > 0 and base.distance_to(c.poles[i - 1]) < 1.45:
			_flash(out, {"a": base + UP * 0.93, "b": c.poles[i - 1] + UP * 0.93, "k": 0.34}, t, grow)
	if not c.trap.is_empty():
		var origin: Vector3 = c.trap.at + UP * 0.059
		for i in 5:
			var d := flat.rotated(UP, i * TAU / 5.0)
			var tip := origin + d * float(c.trap.r) * 0.88 + UP * 0.07 * grow
			_frond(out, origin, tip, d.cross(UP), 0.048, t + i, grow, 0.67 + 0.33 * grow, 2)
	if not c.bloom.is_empty():
		var p: Vector3 = c.bloom.at
		var u := minf(1.0, t / float(c.cfg.flash_s))
		var n := 15 if c.spec.form == "nova" else 7
		for i in n:
			var angle := float(c.bloom.angle) * (-1.0 + 2.0 * i / (n if n == 15 else n - 1))
			var d := flat.rotated(UP, angle)
			_frond(out, p, p + d * float(c.bloom.r), d.cross(UP), 0.079, t, u, 1.0, 4)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for key: String in ["forearmL", "forearmR"]:
			var p: VoxelPart = c.source.by_name.get(key)
			if is_instance_valid(p) and not p.severed:
				for i in 3:
					var axis := p.global_basis.y
					var d := p.global_basis.z.rotated(axis, TAU * i / 3.0 + t * 1.7)
					var a := p.global_position - axis * 0.16 + d * 0.095
					_frond(out, a, a + axis * 0.37 + d * 0.081, axis.cross(d), 0.027, t, 1.0, 0.92, 2)


static func glows(c: Node) -> Array:
	var out := []
	for v: Dictionary in c.veins:
		if v.root.holds() and c.age - v.born < 0.45:
			out.append({"at": v.root.at(), "e": 1.6, "c": GOLD, "r": 1.45})
			break
	if not c.poles.is_empty():
		out.append({"at": c.poles[c.poles.size() >> 1] + UP, "e": 2.3, "c": AMBER, "r": 3.0})
	return out
