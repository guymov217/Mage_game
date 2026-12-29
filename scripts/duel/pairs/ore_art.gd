extends RefCounted
## Black iron hanging in chipped slate. The shell is in two counter-
## rotating halves so the polished seam is visible from either seat.
const UP := Vector3.UP
const CORE := Color("203345")
const STEEL := Color("8aa8c2")
const GLEAM := Color("b8f5ff")
const STONE := [Color("474248"), Color("78747a"), Color("a39c92"), Color("56545c")]


static func dust() -> Dictionary:
	return {"kind": "plaster", "colors": [STONE[0], STONE[2], CORE], "fill": 0.105, "size": 0.075, "climb_s": 0.17, "burn_s": 0.23, "linger_s": 0.57}


static func fragment(p: RigidBody3D, sz: Vector3, i: int) -> void:
	var grey := StandardMaterial3D.new()
	grey.albedo_color = STONE[(i + 1) % 4]
	grey.roughness = 0.91
	var stone := BoxMesh.new()
	stone.size = sz
	stone.material = grey
	var chunk := MeshInstance3D.new()
	chunk.mesh = stone
	p.add_child(chunk)


static func _ball(out: Array, at: Vector3, r: float, shell: bool, t: float, axis: Vector3) -> void:
	var basis := SolidPieces.basis_fwd(axis) if not axis.is_zero_approx() else Basis.IDENTITY
	out.append(VoxelShape.cube(at, 1.05 * r, CORE, 0.15, 1.0, 1.0))
	for i in 9:
		var n := UP.rotated(Vector3.BACK, TAU * i / 9.0 + t * 3.1)
		var seam := basis * n
		out.append(VoxelShape.cube(at + seam * r * 0.62, 0.48 * r, STEEL if i % 3 else CORE, 0.27, 1.0, 1.0))
		var gem := at + seam * r * 0.53 - axis * r * 0.52
		out.append(VoxelShape.cube(gem, 0.18 * r, GLEAM, 1.01 + 0.73 * cos(11.0 * t + i)))
	if not shell:
		return
	for side: int in [-1, 1]:
		for i in 7:
			var a := TAU * i / 7.0 + side * (t * 4.37 + 0.21)
			var n := basis * UP.rotated(Vector3.BACK, a)
			var width := r * (0.87 if i % 2 else 0.79)
			var tip := at + n * width + axis * r * (0.47 + 0.06 * cos(t * 11.0)) * side
			out.append(VoxelShape.cube(tip, 0.72 * r, STONE[(i + side + 1) % 4], 0.075))
			if i % 2:
				out.append(VoxelShape.cube(tip + axis * side * 0.35 * r, 0.41 * r, STONE[2], 0.16))


static func flight(t: float, speed: float, casing: Dictionary) -> Array:
	var out := []
	var r := 0.127 + 0.104 * float(casing.k)
	_ball(out, Vector3.ZERO, r, casing.whole, t, Vector3.FORWARD)
	var wake := minf(speed * t, 1.57)
	for i in 21:
		var u := fposmod((i + 0.5) / 21.0 + t * 1.6, 1.0)
		var ray := UP.rotated(Vector3.BACK, 2.43 * i + t * 3.0)
		var at := Vector3.BACK * wake * u + ray * r * (1.0 - 0.56 * u)
		out.append(VoxelShape.cube(at, r * (1.0 - u) * 0.45, STONE[i % 4] if casing.whole and i % 2 else GLEAM, 0.29 if i % 2 else 0.97))
	return out


static func _chain(out: Array, a: Vector3, b: Vector3, side: Vector3, thick: float, t: float) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / thick))
	for i in n:
		var u := (i + 0.5) / n
		var spot := a.lerp(b, u)
		var end := side * (0.47 if i % 2 else 0.14) * thick
		out.append(VoxelShape.cube(spot + end, thick, CORE, 0.11, 1.0, 0.9))
		out.append(VoxelShape.cube(spot - end, thick * 0.94, STEEL, 0.16, 1.0, 0.92))
		if i % 4 == 1:
			out.append(VoxelShape.cube(spot + side * thick * 0.92, thick * 0.45, GLEAM, 0.48 + 0.47 * cos(u * 6.0 - t * 7.0)))


static func _hang(c: Node, out: Array, e: Dictionary, t: float) -> void:
	var aim: Vector3 = c.flat_aim()
	var side := aim.cross(UP)
	var bar: Vector3 = e.foot + UP * 2.18
	var till := clampf((float(c.cfg.wall_s) - t) * 4.0, 0.10, 1.0)
	var u := lerpf(0.11, 1.0, smoothstep(0.0, float(c.cfg.arm_s) * 0.83, t)) * till
	var head := bar.lerp(e.at, u)
	# A broken chain leaves an opening with no hovering beam through it.
	for n in range(-3, 4):
		var cap := bar + side * n * 0.146 - UP * 0.026 * absi(n)
		out.append(VoxelShape.cube(cap, 0.175 * till, STONE[(n + 3) % 4], 0.1))
		if n % 2 == 0:
			out.append(VoxelShape.cube(cap - aim * 0.104, 0.088 * till, GLEAM, u))
	_chain(out, bar, head, side, 0.083, t)
	_ball(out, head, 0.34 * u, e.whole, t + float(e.phase), aim)


static func _fist(c: Node, out: Array, t: float) -> void:
	var at: Vector3 = c.fist.at
	var way: Vector3 = c.flat_aim()
	var side := way.cross(UP)
	var top := float(c.cfg.raise_s)
	var rise := smoothstep(0.01, top + 0.06, t)
	var back := 1.0 - smoothstep(top + 0.11, top + float(c.cfg.crack_s) * 1.7, t)
	var h := rise * back
	var hand := at + UP * (0.11 + h * 1.56) + way * h * 0.42
	for i in 5:
		var wrist := at.lerp(hand, (i + 0.48) / 5.0)
		for n in 6:
			var rot := way.rotated(UP, TAU * n / 6.0 - i * 0.38 + 1.13 * rise)
			var skin: Color = STONE[(i + n) % 4] if c.fist.whole else STEEL
			out.append(VoxelShape.cube(wrist + rot * 0.295, 0.343 * back, skin if i % 2 == 0 else CORE, 0.12))
	for j in 4:
		var thumb := hand + side * (j - 1.5) * 0.311 + UP * (0.235 + 0.049 * sin(j))
		out.append(VoxelShape.cube(thumb, 0.346 * back, CORE, 0.12, 0.95, 0.9))
		out.append(VoxelShape.cube(thumb - way * 0.245, 0.323 * back, STEEL, 0.2, 0.9, 0.9))
		out.append(VoxelShape.cube(thumb - way * 0.429, 0.103 * back, GLEAM, 0.73 * h))
	_ball(out, hand - side * 0.56 - way * 0.34, 0.255 * back, c.fist.whole, t, side)


static func paint(c: Node, out: Array) -> void:
	var t := float(c.age)
	var way: Vector3 = c.flat_aim()
	for e: Dictionary in c.rack:
		_hang(c, out, e, t)
	if not c.fist.is_empty():
		_fist(c, out, t)
	if not c.trap.is_empty():
		var at: Vector3 = c.trap.at
		_ball(out, at + UP * 0.052, 0.15, c.trap.whole, t, UP)
		for k in 6:
			var ray := way.rotated(UP, TAU * k / 6.0)
			var h := 0.096 + 0.06 * sin(t * 5.0 - k)
			var lip := at + ray * 0.39
			_chain(out, at + UP * 0.049, lip + UP * h, ray.cross(UP), 0.064, t)
			out.append(VoxelShape.cube(lip + UP * h, 0.143, STONE[k % 4], 0.09))
	if float(c.coat) > 0.0 and is_instance_valid(c.source):
		for hand: Dictionary in c.source.arm.values():
			var p: VoxelPart = hand.fore
			if is_instance_valid(p) and not p.missing and not p.severed:
				var palm := p.to_global(Vector3.DOWN * p.half_ext.y)
				_ball(out, palm, 0.155, true, t, -p.global_basis.y.normalized())
				_chain(out, p.global_position, palm, p.global_basis.x, 0.064, t)
	if not c.rail.is_empty():
		var a: Vector3 = c.rail.from
		var b: Vector3 = c.rail.to
		var n := maxi(1, ceili(a.distance_to(b) / 1.69))
		_chain(out, a, b, (c.rail.dir as Vector3).cross(UP), 0.106, t)
		# Seat the polished seam on the iron links. At their centres
		# the smaller seam voxels are buried inside the dark chain.
		var rim := UP.slide(a.direction_to(b)).normalized()*0.068
		var links := maxi(1,ceili(a.distance_to(b)/0.069))
		for link: int in links:
			var streak := a.lerp(b,(link+0.5)/links)+rim
			out.append(VoxelShape.cube(streak,0.077,STEEL if link%7==0 else GLEAM,1.22))
		for i in n:
			var spot := a.lerp(b, fposmod((i + 7.7 * t) / n, 1.0))
			_ball(out, spot, 0.155, t > float(c._bare_ray_until), t + i, c.rail.dir)
	for item: Dictionary in c.cores:
		if not item.seated or not item.on.holds():
			continue
		var outward: Vector3 = item.on.out()
		var spot: Vector3 = item.on.at() + outward * 0.08
		var u := clampf((float(item.until_s) - t) * 6.0, 0.13, 1.0)
		var weight := (0.116 if item.leg else 0.154) * u
		_ball(out, spot, weight, false, t * 0.29, outward)
		for i in 4:
			var a := 0.27 * sin(t * 9.0 + i) * (1.0 - minf(1.0, t - float(item.born)))
			var sag := spot - UP * weight * (i + 1) * 0.46 + outward * weight * (0.39 + a)
			out.append(VoxelShape.cube(sag, weight * (0.87 - i * 0.128), STEEL if i % 2 else CORE, 0.17, 1.0, 0.74))
	for event: Dictionary in c.cracks:
		var u := (t - float(event.born)) / float(c.cfg.crack_s)
		var basis := SolidPieces.basis_fwd(event.n)
		for i in 14:
			var ray := basis * UP.rotated(Vector3.BACK, TAU * i / 14.0)
			var tip: Vector3 = event.at + ray * u * (0.83 + 0.27 * cos(i)) + UP * (0.32 * u - 0.69 * u * u)
			out.append(VoxelShape.cube(tip, (1.0 - u) * 0.158, STONE[i % 4], 0.17))
			out.append(VoxelShape.cube(tip.lerp(event.at, 0.23), (1.0 - u) * 0.087, GLEAM, 1.2))
