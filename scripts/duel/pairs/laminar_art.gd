extends RefCounted
## A straight, open-sided glass spine. The cage catches reflections while a
## single point of white travels down its core. Droplets only fall after impact.
const GLASS := [Color("11508d"), Color("2987bb"), Color("46d5e6"), Color("b1f7ef")]
const PEARL := [Color("c5f1fc"), Color("f4fff4"), Color("96e2f2")]
const UP := Vector3.UP


static func point(out: Array, q: Vector3, s: float, color: Color, emit := 0.18) -> void:
	if s > 0.006:
		out.append(VoxelShape.cube(q, s, color, emit, 0.95, 0.95))


static func rod(out: Array, a: Vector3, b: Vector3, radius: float, t: float, icy := false) -> void:
	var dir := a.direction_to(b)
	if dir.is_zero_approx():
		return
	var side := dir.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var top := side.cross(dir).normalized()
	var n := clampi(ceili(a.distance_to(b) / maxf(radius * 0.79, 0.055)), 2, 186)
	for j in n + 1:
		var u := float(j) / n
		var q := a.lerp(b, u)
		var beat := posmod(j - int(t * 38.0), 16)
		var edge := radius * (0.75 + 0.25 * smoothstep(0.0, 0.16, u))
		if icy:
			edge *= 1.19 - u * u
		point(out, q, radius * 1.04, PEARL[1], 0.91 if beat <= 1 else 0.45)
		point(out, q + side * edge, radius * 0.79, PEARL[2] if icy else GLASS[1], 0.23)
		point(out, q - side * edge, radius * 0.79, GLASS[3] if beat <= 1 or icy else GLASS[2], 0.34)
		if j % 5 == 0 or j == n:
			for sign_: float in [-1.0, 1.0]:
				point(out, q + top * sign_ * edge, radius * 0.62, PEARL[0] if icy else GLASS[2], 0.5)


static func flying(t: float, _speed: float, shell: Dictionary, length: float) -> Array:
	var out := []
	var tail := minf(length, t * 23.0 + 0.24)
	rod(out, Vector3.BACK * tail, Vector3.FORWARD * 0.062, 0.093, t, bool(shell.frozen))
	return out


static func _wall(out: Array, c: Node, t: float, flat: Vector3) -> void:
	var side := flat.cross(UP)
	var half := float(c.cfg.slab_k) * float(c.spec.radius_m) / maxi(1, int(c.cfg.post_n) - 1)
	var height := float(c.cfg.post_h) * smoothstep(0.0, 0.18, t)
	for i in c.posts.size():
		var q: Vector3 = c.posts[i]
		var n := sin(t * 5.6 + i * 0.75)
		for j in 19:
			var a := q + UP * ((j + 0.5) * height / 19.0)
			var sheen := posmod(i * 3 - j - int(t * 8.0), 19)
			point(out, a, 0.117, PEARL[1] if sheen < 2 else GLASS[2], 0.36 if sheen < 2 else 0.17)
			for s: float in [-1.0, 1.0]:
				point(out, a + side * s * half * 0.67, 0.111, GLASS[0] if s > 0.0 else GLASS[1], 0.15)
		rod(out, q + UP * height, q + UP * height + side * half * 1.88, 0.065, t)
		for j in 3:
			point(out, q + UP * (height + j * 0.068 + 0.02 * n), 0.085 - j * 0.017, PEARL[1], 0.44)


static func paint(out: Array, c: Node) -> void:
	var t: float = c.age
	var flat: Vector3 = c.flat_aim()
	var edge := flat.cross(UP)
	var r := float(c.cfg.shaft_m)
	for q: Dictionary in c.tails:
		rod(out, q.pos - q.dir * float(c.cfg.reach_rod_m), q.pos, r * 0.79, t)
	for q: Dictionary in c.bars:
		rod(out, q.a, q.b, r, t)
	if not c.ray.is_empty():
		rod(out, c.ray.from, c.ray.to, r, t)
	if c.ring_at.is_finite():
		var rad := float(c.spec.radius_m) * clampf(t / float(c.cfg.ring_s), 0.0, 1.0)
		for i in 12:
			var dir := flat.rotated(UP, TAU * i / 12.0)
			rod(out, c.ring_at + dir * rad * 0.45, c.ring_at + dir * rad, r, t)
	_wall(out, c, t, flat)
	if c.spring.is_finite():
		var h := smoothstep(0.0, float(c.cfg.windup_s), t)
		for i in 7:
			var q: Vector3 = c.spring + flat.rotated(UP, TAU * i / 7.0 + t) * 0.18
			rod(out, q, q + UP * (0.16 + (0.76 + sin(i * 3.8) * 0.3) * h), 0.061, t)
	if not c.trap.is_empty():
		for i in range(-2, 3):
			var a: Vector3 = c.trap.at + edge * i * 0.185 + UP * 0.07
			var length := float(c.trap.r) * (0.82 - absf(i) * 0.22)
			rod(out, a - flat * length, a + flat * length, 0.058, t)
			var open := smoothstep(0.0, float(c.cfg.arm_s), t)
			point(out, a + UP * open * (0.18 - 0.05 * absf(i)), 0.11, PEARL[1], 0.64)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for limb: String in ["forearmL", "forearmR"]:
			var p: VoxelPart = c.source.by_name.get(limb)
			if not is_instance_valid(p) or p.severed or p.missing:
				continue
			for j in 4:
				var a := p.global_position + p.global_basis.x.rotated(p.global_basis.y.normalized(), j * PI / 2.0 + t * 2.31) * 0.115
				rod(out, a - p.global_basis.y * 0.17, a + p.global_basis.y * 0.16, 0.036, t)


static func glow(c: Node) -> Array:
	if not c.posts.is_empty():
		return [{"at": c.posts[c.posts.size() >> 1] + UP, "c": GLASS[2], "r": 3.4, "e": 0.78}]
	if not c.ray.is_empty():
		return [{"at": c.ray.to, "c": GLASS[3], "r": 1.76, "e": 0.71}]
	return []
