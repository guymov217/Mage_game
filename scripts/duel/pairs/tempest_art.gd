extends RefCounted
## Three broken fronts of white wind carry the lightning. Column and
## curtain use the same split plume, blown up or sideways respectively.
const UP := Vector3.UP
const MIST := Color("adcde0")
const ICE := Color("e6ffff")
const HOT := Color("ffed97")
const BOLT := Color("fffceb")
const RAIN := Color("536999")


static func squall() -> Dictionary:
	return {"kind": "plaster", "colors": [ICE, MIST, HOT], "cold": [RAIN, MIST], "size": 0.046,
		"fill": 0.083, "climb_s": 0.079, "burn_s": 0.17, "linger_s": 0.58, "top": 0.88}


## Keep fork endpoints on the actual contacts. A dim wake traces the
## preceding jump until the charge at the next link goes out.
static func _wire(out: Array, a: Vector3, b: Vector3, t: float, f: float) -> void:
	var length_ := a.distance_to(b)
	var n := clampi(ceili(length_ / 0.074), 2, 220)
	var side := a.direction_to(b).cross(UP).normalized()
	var prior := a
	var sections := clampi(ceili(length_ / 0.41), 2, 34)
	for i in sections:
		var u := (i + 1.0) / sections
		var next := a.lerp(b, u) + (side * cos(t * 13.0 + i * 4.4) + UP * sin(i * 2.41 - t * 15.0)) * sin(u * PI) * minf(0.14, length_ * 0.044)
		var count := maxi(2, ceili(float(n) / sections))
		for j in count:
			var at := prior.lerp(next, float(j) / count)
			out.append(VoxelShape.cube(at, 0.052 + 0.056 * f, BOLT if (j + i) % 4 else HOT, 1.1 * f + 0.46))
			if (i + j) % 3 == 2:
				out.append(VoxelShape.cube(at - UP * 0.074 - side * 0.064, 0.046 + 0.04 * f, RAIN, 0.34))
		prior = next


static func _cone(c: Node, out: Array, g: Dictionary, t: float) -> void:
	var d: Vector3 = g.dir
	var right := d.cross(UP).normalized()
	if right.is_zero_approx():
		right = Vector3.RIGHT
	var high := right.cross(d)
	var first := float(c.wind.head(g))
	var tail := float(c.wind.tail(g))
	var base: Vector3 = g.from
	# Each rib stays inside the cone, even when the player turns the ray.
	# Draw a chevron over each flank and streamers behind the crest.
	for i in 21:
		var lateral := -1.0 + i * 0.1
		var yaw := float(g.half) * lateral * 0.95
		var rise := sqrt(maxf(0.0, 1.0 - lateral * lateral)) * sin(i * 2.23 + t * 3.88)
		var axis := d.rotated(high, yaw).rotated(right, rise * float(g.half) * 0.59).normalized()
		var cap := first
		# Ground, props and real cover trim the visible front too.
		var ray := PhysicsRayQueryParameters3D.create(base, base + axis * first, c.MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			cap = base.distance_to(hit.position)
		if cap <= tail + 0.025:
			continue
		var wide := 0.83 + 0.24 * sin(i * 2.516 + t * 6.0)
		for j in 17:
			var u := fposmod(j / 17.0 + i * 0.93 - t * 1.43, 1.0)
			var r := lerpf(cap, tail, u * u)
			var at := base + axis * r
			var w := (0.151 - u * 0.099) * wide
			var col := ICE if u < 0.28 else (MIST if j % 4 else RAIN)
			if absf(lateral) > 0.92 or (i % 6 == 3 and j % 2 == 0):
				col = HOT
			out.append(VoxelShape.cube(at, w, col, 0.86 if col == HOT else 0.48))
			if u < 0.2 and i % 3 == 0:
				out.append(VoxelShape.cube(at - axis * 0.1 + high * 0.07, w * 0.79, BOLT, 0.88))


static func _wheel(c: Node, out: Array, g: Dictionary, t: float) -> void:
	var source: Vector3 = g.from
	var reach := float(c.wind.head(g))
	var aft := float(c.wind.tail(g))
	var twist: bool = c.spec.form == "burst"
	var spring: bool = c.spec.form == "rune"
	for i in 13:
		for j in 23:
			var u := j / 22.0
			var turn := i * TAU / 13.0 + u * (0.92 if twist else 0.18) + t * (5.3 if twist else 1.1)
			var dir := Vector3.RIGHT.rotated(UP, turn)
			var height := 0.72 * sin(u * PI * 1.55 + i * 2.35)
			if spring:
				height = u * 1.94
			var pos := source + dir * lerpf(reach, aft, u * 0.9) + UP * height
			var color := HOT if j in [2, 3, 4, 13] else (MIST if i % 2 else ICE)
			out.append(VoxelShape.cube(pos, 0.161 - u * 0.088, color, 0.69 if j < 5 else 0.37))


static func _vent(c: Node, out: Array, base: Vector3, t: float) -> void:
	# An open funnel, with ribbons folded outwards at the lip.
	for i in 9:
		for j in 31:
			var u := fposmod(j / 31.0 + t * 0.77 + i / 9.0, 1.0)
			var dir := Vector3.RIGHT.rotated(UP, TAU * i / 9.0 + u * 4.03 - t * 3.45)
			var width := float(c.cfg.vent_m) * (0.12 + 0.67 * u * u)
			var at := base + dir * width + UP * (0.04 + float(c.cfg.vent_h) * u)
			out.append(VoxelShape.cube(at, 0.104 + 0.081 * u, HOT if i % 3 == 2 else (MIST if j % 4 else ICE), 0.65))
	for i in 12:
		var dir := Vector3.RIGHT.rotated(UP, TAU * i / 12.0 - t * 1.4)
		for j in 14:
			var u := j / 14.0
			var at := base + dir.rotated(UP, u) * u * float(c.cfg.vent_m) + UP * (0.047 + u * 0.08)
			out.append(VoxelShape.cube(at, 0.077 + 0.041 * u, ICE if i % 3 else HOT, 0.38))


static func _wall(c: Node, out: Array, base: Vector3, t: float, i: int) -> void:
	var dir: Vector3 = c.flat_aim()
	var side := dir.cross(UP)
	var sign_ := 1.0 if i % 2 else -1.0
	for j in 5:
		for l in 18:
			var u := fposmod(l / 18.0 + t * 0.83 + j * 0.2, 1.0)
			var a := u * 4.81 + i * 3.04 + j * 0.22
			var at := base + UP * (u * float(c.cfg.wall_h))
			at += dir * sign_ * (cos(a) * 0.36 + 0.14) + side * ((j - 2.0) * 0.121 + sin(a) * 0.28)
			out.append(VoxelShape.cube(at, 0.13, HOT if j == 2 else (ICE if j == 4 else MIST), 0.85 if j == 2 else 0.37))


static func paint(c: Node, out: Array) -> void:
	var t: float = c.age
	for g: Dictionary in c.wind.gusts:
		if g.ring:
			_wheel(c, out, g, t)
		else:
			_cone(c, out, g, t)
	for i in c.columns.size():
		if c.spec.form == "wall":
			_wall(c, out, c.columns[i], t, i)
		else:
			_vent(c, out, c.columns[i], t)
	for arc: Dictionary in c.arcs:
		var f := clampf(1.0 - (t - float(arc.born)) / float(c.cfg.after_s), 0.0, 1.0)
		_wire(out, arc.from, arc.to, t, f)
	if not c.trap.is_empty():
		var base: Vector3 = c.trap.at
		for i in 5:
			var side := Vector3.RIGHT.rotated(UP, i * TAU / 5.0)
			for j in 14:
				var u := j / 14.0
				var p := base + side.rotated(UP, u * 0.74) * (0.22 + 0.87 * u) + UP * (0.067 + 0.24 * u * u)
				out.append(VoxelShape.cube(p, 0.098, HOT if j < 4 else ICE, 0.57))
	if c.coat > 0.0 and is_instance_valid(c.source):
		var base: Vector3 = c.source.torso.global_position
		for i in 6:
			for j in 13:
				var u := j / 12.0
				var side := Vector3.RIGHT.rotated(UP, i * TAU / 6.0 - 1.2 * u + t * 3.23)
				var at := base + UP * (0.37 - u * 0.74) + side * (0.37 + u * 0.11)
				out.append(VoxelShape.cube(at, 0.086, HOT if j < 4 else MIST, 0.57))
