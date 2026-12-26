extends RefCounted
## The current lies flush with the floor, like gold solder between dark
## tiles. At release the whole lattice opens at once, right up to the
## elbows and knees. No airborne fork, lightning jump or pulsing crown.
const UP := Vector3.UP
const BLUE := Color("1556ac")
const RIM := Color("3aaafa")
const FOAM := Color("bcfbff")
const SEA := [Color("04296e"), BLUE, Color("14438a"), RIM]
const YELLOW := Color("ffbf17")
const FLASH := Color("fff4a9")


static func flash() -> Dictionary:
	return {"kind": "plaster", "colors": [YELLOW, FLASH, RIM], "cold": [BLUE, FOAM], "emit": 0.9, "size": 0.06,
		"fill": 0.13, "climb_s": 0.06, "burn_s": 0.15, "linger_s": 0.68, "top": 0.79}


## A chisel-nosed roll of water with a pair of fins unravelling behind it.
static func jet(t: float, speed: float) -> Array:
	var out := []
	var length_ := minf(1.78, t * speed)
	for i in range(-4, 5):
		var a := i * 0.077
		for j in 6:
			var p := Vector3(a, sin(j * 0.8 + a + t * 7.0) * 0.086, absf(a) * 0.41 + j * 0.088)
			var c: Color = FOAM if j == 0 else (YELLOW if j == 2 else SEA[(i + j + 8) % 4])
			out.append(VoxelShape.cube(p, 0.096, c, 0.58 if j == 2 else 0.24, 1.0, 1.0))
	for side in [-1.0, 1.0]:
		for j in 22:
			var u := j / 22.0
			var pos := Vector3(float(side) * (0.14 + u * 0.18), sin(4.1 * u + t * 6.4) * 0.165, 0.38 + length_ * u)
			out.append(VoxelShape.cube(pos, 0.105 - u * 0.068, FOAM if j % 5 == 0 else RIM, 0.31, 1.0, 0.93))
	return out


static func _sheet(c: Node, out: Array, t: float, snap: float) -> void:
	var cells: Dictionary = c.pool.cells
	for k: Vector2i in cells:
		var n: int = cells[k].n
		var base: Vector3 = c.pool.place(k)
		var wave := sin(4.7 * base.x + 3.11 * base.z - t * 4.72)
		var border := not cells.has(k + Vector2i.RIGHT) or not cells.has(k + Vector2i.UP)
		var tint: Color = (FOAM if n % 4 == 0 else RIM) if border else SEA[n % 3]
		out.append(VoxelShape.cube(base - UP * (0.074 - wave * 0.011), 0.207, tint, 0.13 + snap * 0.33, 1.0, 1.0))
		if border and n % 3 == 0:
			out.append(VoxelShape.cube(base + UP * (0.045 + wave * 0.03), 0.077, FOAM, 0.32))
		if not c.live_wire:
			continue
		# Broken stair runs branching into ripples, following the tile
		# graph: hot lines cannot span a missing or frozen patch.
		var across := posmod(k.x + floori(k.y / 2.0), 5) == 1
		var along := posmod(k.y - floori(k.x / 3.0), 7) == 3
		if not across and not along and n % 15 != 3:
			continue
		var d := Vector3.BACK if across else Vector3.RIGHT
		var offset := d.cross(UP)
		for j in range(-1, 2):
			var at := base + UP * (0.052 + snap * 0.039) + d * (j * 0.065) + offset * (0.019 if j == 0 else -0.023)
			out.append(VoxelShape.cube(at, 0.063 + snap * 0.034, FLASH if snap > 0.14 or n % 4 == 0 else YELLOW, 0.79 + snap * 0.52))


## The sluice runs downhill from a scalloped lip to a broad foot.
## Horizontal weirs, high on the flanks, low over the centre.
static func _weir(c: Node, out: Array, t: float) -> void:
	var across: Vector3 = c.flat_aim().cross(UP)
	var front: Vector3 = c.flat_aim()
	var n: int = c.posts.size()
	for i in n:
		var v := absf(2.0 * i / maxi(1, n - 1) - 1.0)
		for j in 6:
			var h := float(c.cfg.wall_h) * (0.57 + 0.43 * v) + 0.094 * sin(t * 4.6 + i * 1.7 + j * 0.34)
			var base: Vector3 = c.posts[i] + across * ((j - 2.5) * 0.125)
			for l in 15:
				var u := fposmod(l / 15.0 + t * 0.91 + j * 0.12, 1.0)
				var at := base + UP * (h * (1.0 - u * u)) + front * (0.45 * u + 0.31 * sin(u * PI) - 0.21)
				var color: Color = FOAM if u < 0.13 or u > 0.91 else SEA[(i + j + l) % 4]
				if c.live_wire and (absf(u - 0.42) < 0.048 or (j == 2 and l % 2 == 0)):
					color = YELLOW
				out.append(VoxelShape.cube(at, 0.132 + 0.051 * u, color, 0.82 if color == YELLOW else 0.18, 1.0, 0.89))


static func _light_joints(c: Node, out: Array, t: float) -> void:
	for m: Dictionary in c.marks:
		var f: Fighter = m.f
		if not is_instance_valid(f):
			continue
		var k := clampf(1.0 - (t - float(m.start)) / float(c.cfg.sheen_s), 0.0, 1.0)
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			if p != m.p and not p.part_name.begins_with("shin") and not p.part_name.begins_with("forearm"):
				continue
			var pos := p.to_global(p.ca) if p != m.p else p.global_position
			for j in 6:
				var d := Vector3.RIGHT.rotated(UP, j * TAU / 6.0 + t * 5.0)
				var at := pos + d * (maxf(p.half_ext.x, p.half_ext.z) + 0.043 + k * 0.068) + UP * 0.041 * sin(j * 4.2)
				out.append(VoxelShape.cube(at, 0.044 + k * 0.089, YELLOW if j % 3 else FLASH, k + 0.43))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	var snap := clampf(1.0 - (t - float(c.snapped)) / 0.227, 0.0, 1.0) if c.live_wire else 0.0
	_sheet(c, out, t, snap)
	_weir(c, out, t)
	_light_joints(c, out, t)
	for q: Dictionary in c.rushes:
		var a: Vector3 = q.a
		var b: Vector3 = q.b
		var n := clampi(ceili(a.distance_to(b) / 0.092), 1, 148)
		var side := a.direction_to(b).cross(UP).normalized()
		for i in n:
			var u := float(i) / n
			var pos := a.lerp(b, u) + UP * sin(u * 12.0 - t * 7.0) * 0.054
			out.append(VoxelShape.cube(pos, 0.112, FLASH if q.has("grounded") else RIM, 0.38))
			out.append(VoxelShape.cube(pos + side * 0.086, 0.079, YELLOW if i % 6 else FOAM, 0.91))
	for base: Vector3 in c.fountains:
		var side := c.flat_aim() as Vector3
		side = side.rotated(UP, base.x * 8.4)
		for i in 22:
			var u := fposmod(i / 22.0 + t * 1.23, 1.0)
			var h := 1.92 if c.spec.form == "raise" else 0.97
			var pos := base + UP * 4.0 * h * u * (1.0 - u) + side * (u - 0.5) * 0.94
			out.append(VoxelShape.cube(pos, 0.157 - 0.052 * u, YELLOW if c.live_wire and i % 5 == 1 else RIM, 0.57))
	if not c.trap.is_empty() or (c.coat > 0.0 and is_instance_valid(c.source)):
		var worn: bool = c.coat > 0.0
		var centre: Vector3 = c.source.torso.global_position if worn else c.trap.at + UP * 0.067
		var forward: Vector3 = c.flat_aim()
		var side := forward.cross(UP)
		for j in range(-1, 2):
			for i in 17:
				var u := i / 16.0
				var at := centre + side * ((u - 0.5) * (0.68 if worn else 1.17))
				var lift := j * 0.18 + 0.069 * sin(u * TAU + t * 4.7)
				at += UP * lift + forward * 0.27 if worn else forward * lift
				out.append(VoxelShape.cube(at, 0.077, YELLOW if j == 0 else RIM, 0.65))
