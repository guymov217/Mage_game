extends RefCounted
## ICE THAT WORKS WITH LIGHT. Voxel crystals, bars of light and the search for whatever in the arena throws light back.
const CORE := Color("eafcff")
const ICE := [Color("7fe3ff"), Color("4cc7f0"), Color("b6f2ff"), Color("2a93c9")]
const GOLD := Color("fffbe0")
const EDGE := [Color("ff2f4e"), Color("ffb81f"), Color("2f6bff")]   # the three child rays: red, gold and blue edges
const UP := Vector3.UP


static func rnd(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


## A six-sided crystal standing along the frame's Y: a bright heart, stepped shoulders, a point. `lit` 0..1 fills it with light.
static func spire(out: Array, t: Transform3D, tall: float, wide: float, lit: float, seed_ := 0) -> void:
	var s := maxf(0.055, wide / 4.2)
	var rows := maxi(3, int(tall / s))
	for y in rows:
		var u := float(y) / (rows - 1)
		var r := wide * 0.5 * (0.72 + 0.28 * minf(1.0, u * 4.0)) * (1.0 if u < 0.62 else maxf(0.12, 1.0 - (u - 0.62) / 0.42))
		if y % 2 == 0:
			out.append(VoxelShape.cube(t * Vector3(0, y * s, 0), maxf(s, r * 1.25), CORE.lerp(GOLD, lit), 0.35 + 2.0 * lit, 1.0, 0.6))
		for k in 6:
			var a := TAU * k / 6.0 + 0.26
			var face: Color = ICE[(k + seed_ + (1 if y % 5 == 0 else 0)) % 4]
			out.append(VoxelShape.cube(t * Vector3(cos(a) * r, y * s, sin(a) * r), s * 1.12, face.lerp(CORE, lit * 0.6), 0.22 + 1.1 * lit, 1.0, 0.9))


## A cluster: one great spire and smaller ones leaning out of its foot.
static func cluster(out: Array, at: Vector3, axis: Vector3, size: float, lit: float, grow: float, seed_ := 0) -> void:
	var up := axis.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.FORWARD).normalized()
	var base := Basis(side, up, side.cross(up)).orthonormalized()
	spire(out, Transform3D(base, at), size * grow, size * 0.42, lit, seed_)
	for k in 5:
		var a := TAU * k / 5.0 + rnd(seed_, k) * 0.8
		var lean := (up + (side * cos(a) + side.cross(up) * sin(a)) * (0.65 + 0.5 * rnd(seed_, k + 7))).normalized()
		var s2 := lean.cross(side).normalized()
		var g := clampf(grow * 1.6 - 0.12 * k, 0.0, 1.0)
		if g > 0.05:
			spire(out, Transform3D(Basis(s2, lean, s2.cross(lean)).orthonormalized(), at), size * g * (0.42 + 0.26 * rnd(seed_, k + 3)), size * 0.21, lit, seed_ + k)


## A bar of light: a solid square rod, white in the heart and coloured on all four sides. It never thins away. It is eaten
## from its tail, block by block, and the last blocks land where it struck.
static func bar(out: Array, a: Vector3, b: Vector3, wide: float, edge: Color, k: float, age := 0.0) -> void:
	var run := a.distance_to(b)
	if run < 0.05 or k <= 0.02:
		return
	var axis := (b - a) / run
	var side := axis.cross(UP).normalized() if absf(axis.y) < 0.98 else Vector3.RIGHT
	var lift := side.cross(axis)
	var step := maxf(0.09, wide * 1.0)
	var n := clampi(int(run / step), 1, 150)
	var tail := 1.0 - minf(1.0, k * 1.9)
	for i in n:
		var u := (i + 0.5) / n
		if u < tail:
			continue
		var p := a.lerp(b, u)
		var near_tail := clampf((u - tail) * 9.0, 0.0, 1.0) if tail > 0.0 else 1.0
		var w := wide * (0.55 + 0.45 * near_tail)
		if near_tail < 0.75 and i % 2 == 1:
			# The broken end crumbles off in single blocks.
			out.append(VoxelShape.cube(p + (side * sin(i * 2.4) + lift * cos(i * 3.1)) * wide * 1.6, wide * 0.55, edge, 0.9))
			continue
		var beat := 1.0 if (int(u * run / 0.35 - age * 26.0) % 3) != 0 else 1.25
		out.append(VoxelShape.cube(p, w * 1.02, GOLD, 1.5))
		for q: Vector3 in [side, -side, lift, -lift]:
			out.append(VoxelShape.cube(p + q * w * 0.78, w * 0.72 * beat, edge, 0.75))


## Flying matter never fills the player's own eye: a cube shrinks as it nears the camera and is gone at `near_m`. The look only.
static func clear_eye(out: Array, eye: Camera3D) -> Array:
	if eye == null:
		return out
	var t: Dictionary = Tuning.value("lab.eye")
	var at := eye.global_position
	var near := float(t.near_m)
	var clear := float(t.clear_m)
	for c: Array in out:
		var d := at.distance_to(c[0])
		if d < clear:
			c[1] = float(c[1]) * clampf((d - near) / (clear - near), 0.0, 1.0)
	return out


## A flare on a shining face: a four-armed star of cubes.
static func star(out: Array, at: Vector3, size: float, k: float, spin := 0.0) -> void:
	if k <= 0.02:
		return
	out.append(VoxelShape.cube(at, size * 0.42 * k, Color.WHITE, 3.0 * k))
	for arm in 4:
		var a := TAU * arm / 4.0 + spin
		for j in 4:
			out.append(VoxelShape.cube(at + (Vector3(cos(a), 0, 0) + UP * sin(a)) * size * (0.24 + 0.2 * j) * k, size * (0.24 - 0.045 * j) * k, GOLD if j < 2 else ICE[2], 2.4 * k))


## Every shining thing within `r` of `at`: the pairs' own ice, ice and glass props, ice in flight or lodged, frozen floor.
static func mirrors(home: Node, at: Vector3, r: float, most: int) -> Array:
	var out := []
	for c in home._alive():
		for p: Vector3 in c.ice_points():
			if p.distance_to(at) <= r:
				out.append(p)
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.broken and b.kind in ["ice", "glass", "crystal"]:
			var c: Vector3 = b.global_transform * b.local_box.get_center()
			if c.distance_to(at) <= r:
				out.append(c)
	for p: SolidPieces.Piece in home.court.solid.live():
		if p.school == "ice" and p.pos.distance_to(at) <= r:
			out.append(p.pos)
	out.sort_custom(func(a, b): return a.distance_squared_to(at) < b.distance_squared_to(at))
	return out.slice(0, most)
