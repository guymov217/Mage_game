extends "res://scripts/duel/pairs/mass_stone.gd"
## A ringing stone carries one impulse from an entry face to an actual
## exit on the SAME prop. All distances are along the incident vector.
var slab: Breakable
var box_size := Vector3.ZERO
var taps := {}
var lifted := false
var mute := false


func masonry(b: Breakable) -> bool:
	return is_instance_valid(b) and not b.broken and b.family != "tile" and b.kind in ["stone", "marble", "earth", "slate", "plaster"]


func _rear(b: Breakable, at: Vector3, d: Vector3) -> Dictionary:
	if not masonry(b) or absf(d.y) > 0.71:
		return {}
	var depth := Tuning.f("combo.through_blow.depth_m")
	var start_at := at + d * (depth + 0.015)
	var ray := PhysicsRayQueryParameters3D.create(start_at, at - d * 0.086, MASK)
	ray.hit_from_inside = true
	var h := get_world_3d().direct_space_state.intersect_ray(ray)
	if h.is_empty() or SolidPieces.breakable_of(h.collider) != b:
		return {}
	var n: Vector3 = h.normal
	var length := (h.position as Vector3).distance_to(at)
	# Starting inside a fat pillar returns the zero normal. A second
	# prop behind this one does not carry the residual momentum onward.
	if n.dot(d) < 0.15 or length > depth or length < 0.019:
		return {}
	return h


func _lean(f: Fighter, rear: Dictionary) -> Array:
	var best: VoxelPart
	var touch := Vector3.ZERO
	var point: Vector3 = rear.position
	var normal: Vector3 = rear.normal
	var dist := INF
	if not f is Creature and (f.torso.global_position - point).dot(normal) <= 0.0:
		return []
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.alive_count <= 0:
			continue
		var a := p.to_global(p.to_local(point).clamp(-p.half_ext, p.half_ext))
		var gap := (a - point).dot(normal)
		if gap < -0.044 or gap > float(cfg.lean_m):
			continue
		var spread := (a - point).slide(normal)
		if spread.length() > float(cfg.spread_m):
			continue
		var score := spread.length_squared() + gap * gap
		if score >= dist:
			continue
		# The edge of a wall or curved column can recede from the
		# tangent plane. Check the patch under this actual limb too.
		var ray := PhysicsRayQueryParameters3D.create(a + normal * 0.079, a - normal * float(cfg.lean_m), MASK)
		var support := get_world_3d().direct_space_state.intersect_ray(ray)
		if support.is_empty() or SolidPieces.breakable_of(support.collider) != SolidPieces.breakable_of(rear.collider):
			continue
		if not sees(point + normal * 0.045, a + normal * 0.055):
			continue
		dist = score
		touch = a
		best = p
	return [best, touch] if best != null else []


func _ring(b: Breakable, at: Vector3, d: Vector3, k: float) -> void:
	if retired or mute or not masonry(b) or d.is_zero_approx():
		return
	d = d.normalized()
	var exit := _rear(b, at, d)
	if exit.is_empty():
		note("insulated")
		pulse(at, -d, "split")
		return
	pulse(at, d, "echo", exit.position)
	note("rang", exit.position)
	for f: Fighter in others():
		if supports(f):
			var part := _lean(f, exit)
			if not part.is_empty() and punch(f, part[0], part[1], d, k * Tuning.f("combo.payload_share")):
				note("through", part[0])


func surface(hit: Dictionary, k: float) -> void:
	# SolidPieces already submits the rock's physical blow to the prop.
	var b := SolidPieces.breakable_of(hit.get("collider"))
	if masonry(b):
		_ring(b, hit.at, hit.dir, k)
	else:
		pulse(hit.at, -hit.dir, "split")


func _tap(b: Breakable, at: Vector3, d: Vector3, k: float) -> void:
	if not masonry(b):
		return
	_ring(b, at, d, k)
	if not taps.has(b.get_instance_id()):
		taps[b.get_instance_id()] = true
		b.struck(at, budget * float(cfg.hit_k) * k, d)


func _peal(r: float, cone: bool) -> void:
	var a := feet_point() + UP * 0.96
	var ball := SphereShape3D.new()
	ball.radius = r
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = MASK
	query.transform = Transform3D(Basis.IDENTITY, a)
	var space := get_world_3d().direct_space_state
	var seen := {}
	for hit: Dictionary in space.intersect_shape(query, 96):
		var b := SolidPieces.breakable_of(hit.collider)
		if not masonry(b) or seen.has(b.get_instance_id()):
			continue
		seen[b.get_instance_id()] = true
		var bounds := Growth.box_of(b)
		if bounds.end.y < a.y - 0.59:
			continue
		# The same strikes with or without a hidden body. Sample along
		# the visible span. Nothing steers toward a concealed opponent.
		var anchor := a.clamp(bounds.position, bounds.end)
		var side := a.direction_to(anchor).cross(UP).normalized()
		var marks := [anchor]
		for i in 4:
			for s: int in [-1, 1]:
				var q := (anchor + side * ((i + 1) * 0.97 * s)).clamp(bounds.position, bounds.end)
				if q.distance_to(anchor) > 0.51 and not marks.has(q):
					marks.append(q)
		for target: Vector3 in marks:
			var d := a.direction_to(target)
			if d.is_zero_approx() or (cone and d.dot(flat_aim()) < cos(deg_to_rad(float(cfg.half_deg)))):
				continue
			var ray := PhysicsRayQueryParameters3D.create(a, a + d * r, MASK)
			var touch := space.intersect_ray(ray)
			if not touch.is_empty() and SolidPieces.breakable_of(touch.collider) == b:
				_tap(b, touch.position, d, 1.0)
				if not is_instance_valid(b) or b.broken:
					break
	sweep(r, cone)
	cue("chunk_rise", a)


func burst() -> void:
	_peal(float(cfg.burst_m), true)


func nova() -> void:
	_peal(float(cfg.nova_m), false)


func spray(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or age < beat_at or jet.hit.is_empty():
		return
	beat_at = age + float(cfg.beat_s)
	if is_instance_valid(jet.hit.get("fighter")):
		receive(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	else:
		_tap(SolidPieces.breakable_of(jet.hit.get("collider")), jet.to, jet.dir, 1.0)


func build(at: Vector3, post: bool) -> void:
	lifted = post
	box_size = Vector3(float(cfg.post_m), float(cfg.monolith_m), float(cfg.post_m)) if post else Vector3(
		float(cfg.wall_half_m) * 2.0, float(cfg.wall_height_m), float(cfg.wall_depth_m))
	var shape := BoxShape3D.new()
	shape.size = box_size
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape
	check.collision_mask = MASK | VoxelPart.LAYER_BODY
	var mid := UP * box_size.y * 0.5
	var d := flat_aim()
	var yaw := atan2(d.x, d.z)
	for j in 10:
		var base := ground(at - d * 0.115 * j + UP * 0.06)
		if not base.is_finite() or absf(at.y - base.y) > 0.14 or not sees(at + UP * 0.5, base + UP * 0.5):
			break
		check.transform = Transform3D(Basis(UP, yaw), base + mid + UP * 0.037)
		if not get_world_3d().direct_space_state.intersect_shape(check, 1).is_empty():
			continue
		slab = Breakable.make(court, "ac_low_wall", "stone", base, yaw, shape, mid, [], {}, false, float(cfg.prop_hp_k))
		slab.local_box = AABB(mid - box_size * 0.5, box_size)
		slab.has_chunk_model = false
		slab.hit.connect(_incoming)
		note("monolith" if post else "soundboard", base)
		cue("chunk_rise", base)
		return
	note("occupied")


func _incoming(b: Breakable, at: Vector3, J: float, dir: Vector3) -> void:
	if b == slab and not mute and not retired:
		_ring(b, at, dir, clampf(J / maxf(1.0, budget), 0.42, 1.0))


func _lean_post() -> void:
	for f: Fighter in others():
		if not supports(f):
			continue
		var p := brushes(f, slab.global_position + UP, float(cfg.post_m))
		if p == null:
			continue
		var local := slab.to_local(p.global_position)
		var face := slab.to_global(local.clamp(slab.local_box.position, slab.local_box.end))
		var edge := p.to_global(p.to_local(face).clamp(-p.half_ext, p.half_ext))
		var d := slab.global_position.direction_to(face).slide(UP).normalized()
		if edge.distance_to(face) <= float(cfg.lean_m) and sees(face + d * 0.046, p.global_position):
			receive(f, p, edge, (d + UP * 0.35).normalized())


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school != "space":
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r:
			p.set_meta(&"unbound", true)
			note("unbound")
	if stop_at(at, r) or (is_instance_valid(slab) and slab.local_box.grow(r).has_point(slab.to_local(at))):
		mute = true
		note("unbound")


func _remove() -> void:
	if is_instance_valid(slab) and not slab.broken and slab.is_inside_tree() and not slab.is_queued_for_deletion():
		slab.away()
	slab = null


func work(dt: float) -> void:
	super(dt)
	if is_instance_valid(slab) and not slab.broken:
		if retired or age >= minf(spec.duration_s, float(cfg.post_s)):
			_remove()
		elif lifted and not mute and age >= scan_at:
			scan_at = age + float(cfg.scan_s)
			_lean_post()


func busy() -> bool:
	return super() or (is_instance_valid(slab) and not slab.broken)


func retire() -> void:
	super()
	_remove()


func _exit_tree() -> void:
	if is_instance_valid(court) and not court.is_queued_for_deletion():
		_remove()
	super()


func paint(out: Array) -> void:
	super(out)
	if is_instance_valid(slab) and not slab.broken:
		Art.slab(out, slab, box_size, age, mute)
