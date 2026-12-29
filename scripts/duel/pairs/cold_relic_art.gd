extends RefCounted
const Rib := preload("res://scripts/duel/pairs/rib_walker_art.gd")
const Hands := preload("res://scripts/duel/pairs/bone_hands.gd")
const UP := Vector3.UP
const WHITE := Color("eaffff")
const CYAN := Color("71d9ff")
const INK := Color("193754")
const BLUE := Color("3993df")
const ICE := [INK, BLUE, CYAN, WHITE]


static func mark() -> Dictionary:
	return {"kind":"plaster", "colors":ICE, "cold":[Hands.BONE, Rib.MINT], "size":0.068, "fill":0.12,
		"emit":0.79, "climb_s":0.21, "burn_s":0.18, "linger_s":0.49, "top":0.73}


static func point(out: Array, root: Vector3, d: Vector3, k: float) -> void:
	if k <= 0.03:
		return
	var wing := d.cross(UP).normalized()
	if wing.is_zero_approx():
		wing = Vector3.RIGHT
	for j in 4:
		var p := root + d * k * (0.073 * j)
		out.append(VoxelShape.cube(p, (0.136 - j * 0.022) * k, ICE[j], 0.14 + j * 0.18))
		if j < 3:
			out.append(VoxelShape.cube(p + wing * k * 0.051, k * (0.081 - 0.013 * j), WHITE if j == 2 else CYAN, 0.87))


static func shard(t: float, _speed: float) -> Array:
	var out := []
	for i in 3:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * i / 3.0 + t * 3.1)
		var root := side * 0.221 + Vector3.BACK * 0.22
		Rib.bone(out, root, Vector3.FORWARD * 0.45, 0.086, CYAN if i else WHITE)
		Rib.bone(out, root, Vector3.BACK * 0.12, 0.126, BLUE)
	point(out, Vector3.ZERO, Vector3.FORWARD, 1.84)
	return out


static func spear(t: float, _speed: float) -> Array:
	var out := []
	Rib.bone(out, Vector3.BACK * 0.51, Vector3.FORWARD * 0.24, 0.145, Hands.BONE)
	for i in 3:
		var side := Vector3.RIGHT.rotated(Vector3.FORWARD, TAU * i / 3.0 + t * 5.4)
		point(out, Vector3.FORWARD * 0.12, side * 0.68 + Vector3.BACK, 1.44)
	point(out, Vector3.FORWARD * 0.21, Vector3.FORWARD, 1.63)
	return out


## Read surviving voxels at the instant of freezing. Retain actual
## material colours, limb proportions and existing holes. Do not move
## a dead fighter's joints or rebuild a skeleton in its place.
static func capture(p: VoxelPart) -> Array:
	var source := [p]
	var whole := not p.severed and is_instance_valid(p.fighter)
	if whole:
		source = p.fighter.parts
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var raw := []
	for part: VoxelPart in source:
		if not is_instance_valid(part) or part.missing or (whole and part.severed):
			continue
		var off := Vector3.ZERO
		if whole:
			var bind: Array = part.def.get("pos", [0,0,0])
			off = Vector3(float(bind[0]), float(bind[1]), float(bind[2]))
		var step := maxi(1, int(part.fx.size() / 195))
		for i in range(0, part.fx.size(), step):
			if not part.alive[i]:
				continue
			var a := off + part.local_of(i)
			lo = lo.min(a)
			hi = hi.max(a)
			raw.append([a,part.colors[i]])
	if raw.is_empty():
		return []
	var centre := (lo + hi) * 0.5
	centre.y = lo.y
	var size := hi - lo
	var k := minf(1.78 / maxf(0.025, size.y), 0.91 / maxf(0.025, maxf(size.x, size.z)))
	var map := {}
	for pixel: Array in raw:
		var at: Vector3 = (pixel[0] - centre) * k
		var coord := Vector3i((at / 0.091).round())
		if not map.has(coord):
			map[coord] = [Vector3(coord) * 0.091, (pixel[1] as Color).lerp(CYAN, 0.38)]
	return map.values()


static func seal(out: Array, at: Vector3, t: float) -> void:
	for i in 6:
		var d := Vector3.RIGHT.rotated(UP, TAU * i / 6.0)
		point(out, at + d * 0.11, d + UP * 0.56, 0.85 + 0.09 * sin(t * 4.3 + i))


## The physical ice spine and the voxel print rotate about this same foot.
static func fall_root(e: Dictionary, u: float) -> Vector3:
	var a: Vector3 = e.body.global_position
	if e.hand:
		var reach := float(e.get("claw_m", 0.0))
		return a + UP * 0.205 + (e.way as Vector3) * reach * smoothstep(0.24, 1.0, u)
	return a + UP * (0.091 + 0.19 * u)


static func fall_axis(d: Vector3, u: float) -> Vector3:
	var tilt := pow(u, 1.85) * PI * 0.5
	return UP * cos(tilt) + d * sin(tilt)


static func statue(_c: Node, e: Dictionary, out: Array) -> void:
	var w: Node = e.body
	var a: Vector3 = w.global_position
	var d: Vector3 = e.way
	var side := d.cross(UP)
	var u := float(e.get("fall_u", 0.0))
	var up := fall_axis(d, u)
	var front := up.cross(side)
	var root := fall_root(e, u)
	var g := float(w.growth)
	if e.hand:
		Hands.hand(out, root, d, UP, 1.02, 1.0 if e.struck else u)
		for j in 3:
			point(out, root + side * (j - 1) * 0.15, UP, 0.83)
	else:
		for v: Array in e.print:
			var p: Vector3 = v[0]
			var pos := root + side * p.x + up * p.y * g + front * p.z
			out.append(VoxelShape.cube(pos, 0.126, v[1], 0.16))
		# Four rigid flutes and a rime crest keep the falling edge visible.
		for i in 5:
			var rim := side.rotated(up, TAU * i / 5.0)
			var length := g * (1.19 + 0.15 * sin(i * 2.04))
			Rib.bone(out, root + rim * 0.218, root + rim * 0.155 + up * length, 0.077, CYAN if i % 2 else WHITE)
			point(out, root + rim * 0.155 + up * length, up + rim * 0.19, 1.19 * g)
	if e.mode in ["bolt", "beam", "burst"] and e.top < 0.0:
		for i in 2:
			for j in 7:
				var tip := a + side * (i * 2 - 1) * 0.183 + UP * 0.034
				out.append(VoxelShape.cube(tip - d * j * 0.119, 0.114 - j * 0.011, WHITE if j < 2 else BLUE, 0.58))
				out.append(VoxelShape.cube(tip + d * (0.55 + 0.13 * j), 0.054, CYAN, 0.69))


static func _wall(out: Array, p: Vector3, d: Vector3, h: float) -> void:
	var wing := d.cross(UP)
	for j in 3:
		var root := p + wing * (j - 1) * 0.231
		var tip := root + UP * (h * (1.01 + 0.23 * (j % 2)))
		Rib.bone(out, root + UP * 0.074, tip, 0.131, Hands.IVORY)
		point(out, tip, UP + d * 0.39, 1.23)
	for i in 3:
		var centre := p + UP * h * (0.19 + 0.27 * i)
		Rib.bone(out, centre - wing * 0.311, centre + wing * 0.311 + UP * 0.091, 0.081, BLUE)


## Frozen Dead has a piercing frost line, no solid bars until a real
## body rises. Give each contact a single tapered ice lance with skids.
static func _rime(out: Array, p: Vector3, d: Vector3, h: float) -> void:
	var wing := d.cross(UP)
	for i in 11:
		var u := i * 0.1
		var size := lerpf(0.212, 0.088, u)
		var at := p + UP * (0.1 + 1.11 * h * u)
		out.append(VoxelShape.cube(at, size, INK.lerp(CYAN, u), 0.18))
		out.append(VoxelShape.cube(at - d * size * 0.49, size * 0.46, WHITE, 0.91))
	point(out, p + UP * (0.1 + 1.11 * h), UP, 1.13 * h)
	for sign_: float in [-1.0, 1.0]:
		var foot := p + wing * sign_ * 0.19 + UP * 0.065
		point(out, foot, UP + wing * sign_ * 0.59, 1.28 * h)
		Rib.bone(out, foot - d * 0.46, foot + d * 0.46, 0.079, BLUE)


static func paint(c: Node, out: Array) -> void:
	var d: Vector3 = c.flat_aim()
	var side := d.cross(UP)
	var t := float(c.age)
	var height := 0.18 + 0.82 * smoothstep(0.0, float(c.cfg.arm_s), t)
	for p: Vector3 in c.posts:
		if c.spec.subject == "ice":
			_rime(out, p, d, height)
		else:
			_wall(out, p, d, height)
	for q: Dictionary in c.pulses:
		var u := clampf((t - float(q.born)) / float(q.span), 0.0, 1.0)
		for i in 15:
			var angle := TAU * i / 15.0 if q.ring else (i - 7) * 0.154
			var ray := d.rotated(UP, angle)
			var a: Vector3 = q.a + ray * float(q.r) * sqrt(u) + UP * (0.18 * sin(i * 1.7))
			point(out, a, ray + UP * 0.23, 1.21 - u * 0.96)
	if not c.jet.is_empty():
		var a: Vector3 = c.jet.from
		var b: Vector3 = c.jet.to
		var n := clampi(ceili(a.distance_to(b) / 0.14), 7, 135)
		for i in n:
			var p := a.lerp(b, float(i) / n)
			out.append(VoxelShape.cube(p, 0.151, CYAN if i % 2 else BLUE, 0.52))
			if i % 7 == 0:
				point(out, p, -d + side * 0.49, 0.87)
	if not c.trap.is_empty():
		var a: Vector3 = c.trap.at
		for j in 5:
			var x := a + side * 0.186 * (j - 2)
			var tip := x + d * (0.38 - 0.084 * absf(j - 2)) + UP * 0.087
			Rib.bone(out, x - d * 0.32 + UP * 0.044, tip, 0.073, BLUE)
			point(out, tip, d + UP * 0.46, 0.72)
	if c.coat > 0.0 and is_instance_valid(c.source):
		for s: float in [-1.0, 1.0]:
			var at: Vector3 = c.source.torso.global_position + side * s * 0.36
			for i in 4:
				var p := at + UP * (0.22 - i * 0.134)
				Rib.bone(out, p, p + d * 0.187, 0.088, Hands.BONE)
				point(out, p, UP * 0.55 + side * s, 1.01)


static func caltrops(c: Node, out: Array) -> void:
	var d: Vector3 = c.flat_aim()
	var t := float(c.age)
	for bar: Node in c.bars:
		_wall(out, bar.foot, d, 1.0)
	if is_instance_valid(c.walker):
		var w: Node = c.walker
		Rib.body(out, w, t, Rib.Role.THORNS, w.palm)
		if c.barbed:
			var side: Vector3 = w.face.cross(UP)
			for s: float in [-1.0, 1.0]:
				var shoulder: Vector3 = w.global_position + (UP * 1.18 + side * s * 0.27) * float(w.growth)
				for i in 4:
					point(out, shoulder - UP * 0.105 * i * float(w.growth), side * s + UP * (1.22 - i * 0.29), 1.51 * float(w.growth))
				var crown: Vector3 = w.global_position + UP * 1.62 * float(w.growth)
				point(out, crown + side * s * 0.071 * float(w.growth), UP + side * s * 0.37, 1.17 * float(w.growth))
	for e: Dictionary in c.beds:
		var u := smoothstep(0.0, 0.22, t - float(e.born))
		var fade := smoothstep(0.0, 0.37, float(e.end) - t)
		var n := 6 if c.beds.size() > 4 else 14
		for i in n:
			var way := d.rotated(UP, i * 2.4)
			var p: Vector3 = e.at + way * (float(e.r) * sqrt(float(i) / n) * u) + UP * (0.067 + 0.31 * sin(u * PI))
			var size := fade * (0.69 + 0.31 * cos(i * 1.89))
			Rib.bone(out, p, p + way * 0.15, size * 0.081, Hands.BONE)
			point(out, p, UP + way * 0.31, size)
			point(out, p, way.cross(UP) + UP * 0.33, size * 0.75)
