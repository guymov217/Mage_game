extends RefCounted
## Wide scored dies, square redstone feet and polished horns. The steel
## faces work forward and backward. The trapped joint wears a bent rim.
const UP := Vector3.UP
const CLAY := [Color("61332b"), Color("944632"), Color("c9774c"), Color("5a3540")]
const OXIDE := Color("38424f")
const TIN := Color("c2d1dc")
const HOT := Color("ffba4e")


static func stamp() -> Dictionary:
	return {"kind": "plaster", "colors": [OXIDE, CLAY[2], TIN], "fill": 0.125, "size": 0.073, "climb_s": 0.14, "burn_s": 0.21, "linger_s": 0.61}


static func _die(out: Array, at: Vector3, fwd: Vector3, s: float, t: float, long: bool) -> void:
	var side := fwd.cross(UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var tall := side.cross(fwd)
	var jaw := at + fwd * s * (0.9 + 0.18 * sin(t * 23.0))
	out.append(VoxelShape.cube(at - fwd * s * 0.54, s * 1.95, CLAY[0], 0.0))
	for i in range(-2 if long else -1, 3 if long else 2):
		var brow := jaw + side * s * i
		out.append(VoxelShape.cube(brow - fwd * s * 0.85, s * 1.22, CLAY[abs(i) + 1], 0.05))
		for v: int in [-1, 0, 1]:
			var ray := brow + tall * (s * v)
			out.append(VoxelShape.cube(ray, s * 1.02, OXIDE if v <= 0 else TIN, 0.095, 0.94, 0.94))
			if i == 0 or v == 0:
				out.append(VoxelShape.cube(ray + fwd * s * 0.51, s * 0.43, HOT, 1.12))
		if long and abs(i) == 2:
			for j in 2:
				var horn := brow + side * s * signi(i) * (j + 1) + tall * s * (0.46 + 0.63 * j)
				out.append(VoxelShape.cube(horn, s * (1.14 - 0.24 * j), TIN if j else OXIDE, 0.16, 0.95, 0.87))


static func flight(t: float, speed: float) -> Array:
	var out := []
	_die(out, Vector3.ZERO, Vector3.FORWARD, 0.089, t, false)
	for i in 14:
		var s := fposmod(i / 14.0 + t * 1.77, 1.0)
		var at := Vector3.BACK * s * minf(speed * t, 1.53) + UP.rotated(Vector3.BACK, i * 2.47) * (0.11 + 0.19 * s)
		out.append(VoxelShape.cube(at, 0.084 * (1.0 - s), CLAY[i % 4] if i % 4 else HOT, 0.22 if i % 4 else 1.2))
	return out


static func _anvil(c: Node, out: Array, e: Dictionary, t: float) -> void:
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	var rise: bool = c.spec.form != "wall"
	var foot: Vector3 = e.at
	var u := clampf(t / float(c.cfg.arm_s), 0.05, 1.0)
	var q := clampf((t - float(e.popped)) / float(c.cfg.fling_s), 0.0, 1.0) if float(e.popped) >= 0.0 else 0.0
	var size := (0.195 if rise else 0.154) * (1.0 - q * q)
	var h := float(e.h) * (smoothstep(0.0, 0.9, u) if rise else smoothstep(0.0, 0.57, u))
	var at := foot + UP * (0.108 + h * 0.76)
	for i in 6:
		var stem := foot.lerp(at, (i + 0.42) / 6.0)
		var w := 1.0 if i <= 1 else 0.59
		for j in range(-1, 2):
			var spot := stem + side * w * j * size * 1.39
			out.append(VoxelShape.cube(spot, size * (1.65 if i <= 1 else 1.38), CLAY[(i + abs(j)) % 4], 0.03))
			if j == 0:
				out.append(VoxelShape.cube(spot - aim * size * 0.92, size * (0.51 if i % 2 else 0.77), HOT, 0.18 + u))
	var headed: Vector3 = e.get("dir", aim)
	var punch := sin(PI * q) * 0.78
	_die(out, at + headed * punch, headed, size, t, rise)
	if not rise:
		_die(out, at - aim * size * 0.64 + headed * punch, -aim, size * 0.98, t, false)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	for e: Dictionary in c.anvils:
		_anvil(c, out, e, t)
	if not c.trap.is_empty():
		var way: Vector3 = c.flat_aim()
		for side: int in [-1, 1]:
			_die(out, c.trap.at + UP * 0.083 + way * (0.31 + sin(t * 7.0) * 0.055) * side, -side * way, 0.071, t, true)
	if float(c.coat) > 0.0 and is_instance_valid(c.source):
		for limb: Dictionary in c.source.arm.values():
			var p: VoxelPart = limb.fore
			if is_instance_valid(p) and not p.severed and not p.missing:
				_die(out, p.to_global(Vector3.DOWN * p.half_ext.y * 0.68), -p.global_basis.y.normalized(), 0.063, t, false)
	if not c.front.is_empty():
		var d := float(c.front.d)
		for rib: Dictionary in c.front.ribs:
			if d < float(rib.far):
				var head: Vector3 = c.front.centre + rib.way * d + UP * sin(d * 3.5) * 0.078
				_die(out, head, rib.way, 0.07, t, false)
	if not c.ray.is_empty():
		var a: Vector3 = c.ray.from
		var b: Vector3 = c.ray.to
		var side: Vector3 = (c.ray.dir as Vector3).cross(UP)
		var n := maxi(1, ceili(a.distance_to(b) / 0.14))
		for i in n:
			var s := fposmod((i + t * 14.0) / n, 1.0)
			var along := a.lerp(b, s)
			out.append(VoxelShape.cube(along,0.138,HOT if i%6==0 else TIN,0.97,0.86,0.77))
			for k: int in [-1, 1]:
				out.append(VoxelShape.cube(along + side * k * 0.129, 0.074, TIN if i % 5 else HOT, 0.62))
			if i % 9 == 0:
				_die(out, along, c.ray.dir, 0.074, t, false)
	for mark: Dictionary in c.marks:
		var u := (t - float(mark.born)) / float(c.cfg.fling_s)
		var basis := SolidPieces.basis_fwd(mark.n)
		for k in 12:
			var ray := basis * UP.rotated(Vector3.BACK, k * TAU / 12.0)
			var reach := u * (0.61 if k % 2 else 0.96)
			for j in 3:
				var tip: Vector3 = mark.at + ray * reach * (1.0 - 0.09 * j) + mark.n * u * 0.23
				out.append(VoxelShape.cube(tip, 0.073 * (1.0 - u), HOT if j else TIN, 1.53))
	for fold: Dictionary in c.folds:
		var p: VoxelPart = fold.part
		if not is_instance_valid(p):
			continue
		var way := (p.global_basis * (fold.before as Vector3)).normalized()
		var basis := SolidPieces.basis_fwd(way)
		var at := p.to_global(fold.at)
		for k in 10:
			var ray := basis * UP.rotated(Vector3.BACK, k * TAU / 10.0)
			var edge := at + way * (0.034 if k % 2 else 0.072) + ray * 0.103
			out.append(VoxelShape.cube(edge, 0.066, TIN if k % 2 else OXIDE, 0.13, 0.91, 0.86))
			if k % 2 == 0:
				out.append(VoxelShape.cube(edge.lerp(at, 0.37), 0.038, HOT, 0.65 + 0.48 * cos(t * 12.0 + k)))
