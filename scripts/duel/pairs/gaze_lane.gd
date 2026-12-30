extends RefCounted
## Narrow permission for this caster and this victim, checked again
## at contact. A relation in the opposite direction grants sight only.
const TAG := &"ord_gaze_tunnel"
const UP := Vector3.UP


static func _links(f: Fighter) -> Dictionary:
	if not is_instance_valid(f) or not f.has_meta(TAG):
		return {}
	return f.get_meta(TAG)


static func visible(f: Fighter,other: Fighter) -> bool:
	if not is_instance_valid(f) or not is_instance_valid(other):
		return false
	var actor: Variant = _links(f).get(other.get_instance_id())
	return is_instance_valid(actor) and actor.joins(f,other)


static func open_for(c: Node,f: Fighter) -> bool:
	if c.retired or c.spec.subject!="psychic" or not is_instance_valid(f) or not is_instance_valid(c.source):
		return false
	var actor: Variant = _links(c.source).get(f.get_instance_id())
	return is_instance_valid(actor) and actor.home==c.home and actor.source==c.source and actor.joins(c.source,f)


static func neighbours(c: Node,at: Vector3,r: float,pool: Array) -> Array:
	for actor: Variant in _links(c.source).values():
		if not is_instance_valid(actor) or actor.source!=c.source:
			continue
		for q: Dictionary in actor.links.values():
			if not is_instance_valid(q.f):
				continue
			var f: Fighter = q.f
			if not open_for(c,f) or pool.any(func(item):return item[0]==f):
				continue
			var dist := at.distance_to(f.torso.global_position)
			if dist<=r:
				pool.append([f,dist,f.torso])
	return pool


static func through(c: Node,at: Vector3,d: Vector3,stop: Vector3) -> Fighter:
	if d.is_zero_approx() or not at.is_finite() or not stop.is_finite():
		return null
	var dir := d.normalized()
	var best := float(c.cfg.beam_m) if c.spec.form=="beam" else Tuning.f("aim.max_range_m")
	var candidate: Fighter
	var touched := {}
	for actor: Variant in _links(c.source).values():
		if not is_instance_valid(actor) or actor.source!=c.source or touched.has(actor):
			continue
		touched[actor] = true
		for q: Dictionary in actor.links.values():
			if not is_instance_valid(q.f):
				continue
			var f: Fighter = q.f
			if not open_for(c,f) or not is_instance_valid(f.torso):
				continue
			var here := f.torso.global_position
			var dist := (here-at).dot(dir)
			if dist<=at.distance_to(stop)+0.03 or dist>best or c.sees(at,here):
				continue
			# The physical first contact must have been cover on the
			# intended line. A miss, glance or different body cannot pay.
			var ray := PhysicsRayQueryParameters3D.create(at,here,c.MASK)
			var wall: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
			if wall.is_empty() or stop.distance_to(wall.position)>1.14:
				continue
			var delta := here-(at+dir*dist)
			if delta.slide(UP).length()>0.74 or absf(delta.y)>1.18:
				continue
			candidate = f
			best = dist
	if is_instance_valid(candidate):
		c.note("through_tunnel",candidate.get_instance_id())
	return candidate
