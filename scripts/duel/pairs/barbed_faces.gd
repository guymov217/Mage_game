extends RefCounted
## Rails occupy a physical face. Sample it on both sides of the intended
## cut, so a thin pillar does not grow invisible teeth out into the lane.
const UP := Vector3.UP
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const Metal := preload("res://scripts/duel/pairs/seam_art.gd")
const Etch := preload("res://scripts/duel/pairs/wing_etch.gd")


static func _extent(c: Node, host: Node3D, a: Vector3, n: Vector3, axis: Vector3, half: float) -> float:
	var step := maxf(0.11, half / 8.0)
	var extent := 0.0
	for i in 8:
		var pos := a + axis * minf(half, step * (i + 1))
		var query := PhysicsRayQueryParameters3D.create(pos + n * 0.13, pos - n * 0.14, MASK)
		var h: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(query)
		if h.is_empty() or h.collider != host or n.dot(h.normal) < 0.89 or pos.distance_to(h.position) > 0.072:
			break
		extent = minf(half, step * (i + 1))
		if extent >= half:
			break
	return extent


static func patch(c: Node, host: Node3D, at: Vector3, normal: Vector3, w: float, h: float) -> Dictionary:
	if not is_instance_valid(host) or host.is_queued_for_deletion() or (host is Breakable and host.broken):
		return {}
	var n := normal.normalized()
	var x: Vector3 = n.cross(UP).normalized() if absf(n.y) < 0.82 else c.flat_aim().cross(UP).normalized()
	var y := n.cross(x).normalized()
	if y.y < 0.0:
		y = -y
	var left := _extent(c, host, at, n, -x, w * 0.5)
	var right := _extent(c, host, at, n, x, w * 0.5)
	var bottom := _extent(c, host, at, n, -y, h * 0.5)
	var top := _extent(c, host, at, n, y, h * 0.5)
	if left + right < 0.19 or top + bottom < 0.19:
		return {}
	var a := at + x * (right - left) * 0.5 + y * (top - bottom) * 0.5
	return {"host":host, "a":a, "n":n, "x":x, "y":y, "w":left + right, "h":top + bottom,
		"local":host.to_local(a), "basis":host.global_basis, "own":false, "born":c.age, "end":c.age + float(c.cfg.span_s)}


static func block(c: Node, a: Vector3, pillar: bool, number: int) -> Dictionary:
	var d: Vector3 = c.flat_aim()
	var size := Vector3(0.79, 2.31, 0.74) if pillar else Vector3(0.95, float(c.cfg.slab_m), 0.217)
	var basis := Basis.looking_at(d)
	for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3.ZERO]:
		var foot := Path._floor(c, a + basis * (side * size * 0.41))
		if not foot.is_finite() or absf(foot.y - a.y) > 0.086:
			return {}
	var test := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = size + Vector3(0.058, 0.0, 0.065)
	test.shape = box
	test.transform = Transform3D(basis, a + UP * (size.y * 0.5 + 0.035))
	test.collision_mask = Path.SOLID
	if not c.get_world_3d().direct_space_state.intersect_shape(test, 1).is_empty() or not c.reserve_edge():
		return {}
	var shape := BoxShape3D.new()
	shape.size = size
	var host := Breakable.make(c, "", "iron", a, basis.get_euler().y, shape, UP * size.y * 0.5, [], {}, false, float(c.cfg.wall_hp))
	host.has_chunk_model = false
	host.pid = 173000000 + posmod(int(c.cast_id), 1000000) * 16 + number
	var middle := a + UP * size.y * 0.5
	var at := middle + d * size.z * 0.5
	return {"host":host, "a":at, "n":d, "x":basis.x, "y":UP, "w":size.x, "h":size.y,
		"local":host.to_local(at), "basis":host.global_basis, "own":true, "size":size,
		"born":c.age, "end":c.age + float(c.cfg.span_s)}


static func live(q: Dictionary) -> bool:
	return is_instance_valid(q.host) and q.host.is_inside_tree() and not q.host.is_queued_for_deletion() \
		and not (q.host is Breakable and q.host.broken) and q.host.global_basis.is_equal_approx(q.basis) \
		and q.host.to_global(q.local).distance_to(q.a) < 0.071


static func sample(c: Node, q: Dictionary, f: Fighter) -> Dictionary:
	var best := INF
	var out := {}
	var h := float(q.h) * 0.5
	var w := float(q.w) * 0.5
	var n: Vector3 = q.n
	var depth := float(c.cfg.tooth_m)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing:
			continue
		var g := p.global_position
		var v: Vector3 = g - q.a
		if v.dot(n) < -0.012:
			continue
		var plane: Vector3 = q.a + q.x * clampf(v.dot(q.x), -w, w) + q.y * clampf(v.dot(q.y), -h, h)
		var pt := p.to_global(p.to_local(plane).clamp(-p.half_ext, p.half_ext))
		var dv := pt - plane
		if dv.dot(n) > depth or dv.slide(n).length_squared() > 0.0036:
			continue
		var d := dv.length_squared()
		if d >= best:
			continue
		var query := PhysicsRayQueryParameters3D.create(plane + n * 0.101, plane - n * 0.125, MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.collider != q.host:
			continue
		if not c.sees(plane + n * 0.024, pt + n * 0.039):
			continue
		best = d
		out = {"p":p, "at":pt, "incoming":maxf(0.0, -f.torso.linear_velocity.dot(n))}
	return out


static func paint(c: Node, out: Array) -> void:
	var t := 0.0 if c.quiet else float(c.age) * 4.3
	for q: Dictionary in c.rails:
		if not live(q):
			continue
		var n: Vector3 = q.n
		if q.own:
			var center: Vector3 = q.a - q.n * q.size.z * 0.5
			var nz := maxi(1, ceili(q.size.z / 0.22))
			for j in ceili(q.size.y / 0.215):
				for i in 5:
					for k in nz:
						var p: Vector3 = center + UP * (j * 0.215 + 0.108 - q.h * 0.5) + q.x * (q.w * (i - 2) * 0.20) + n * ((k + 0.5) / nz - 0.5) * q.size.z
						out.append(VoxelShape.cube(p, 0.22, Metal.STEEL if i in [1, 3] and j % 3 == 0 else Metal.BLUE, 0.11, 1.0, 0.81))
			for side: int in [-1, 1]:
				var end: Vector3 = q.a + q.x * 0.46 * q.w * side
				Etch.line(out, end - UP * q.h * 0.5, end + UP * q.h * 0.5, 0.088, Metal.BRASS)
		Metal.ridge(out, q.a, n, q.x, q.y, q.w, q.h, float(c.cfg.tooth_m), t)
	for q: Dictionary in c.spurs:
		if not is_instance_valid(q.p):
			continue
		var a: Vector3 = q.p.to_global(q.lp)
		var n: Vector3 = q.p.global_basis * q.out
		var x := n.cross(UP).normalized() if absf(n.y) < 0.91 else Vector3.RIGHT
		Metal.ridge(out, a, n, x, n.cross(x), 0.39, 0.26, float(c.cfg.tooth_m) * 0.75, t)
