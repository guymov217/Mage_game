extends RefCounted
## A loose block keeps its real collider, mass and place in the debris
## budget. A standing wall, a body or a fallen pier is never ammunition.
const Clear := preload("res://scripts/duel/pairs/ricochet_rubble.gd")
const UP := Vector3.UP
const PASSES := &"snatch_passes"


static func _nearest(c: Node3D, g: Dictionary) -> RigidBody3D:
	var best := float(c.cfg.loot_m)
	var chosen: RigidBody3D
	for obj: Node in c.get_tree().get_nodes_in_group("ammo"):
		var p := obj as RigidBody3D
		if p == null or (not p is Breakable.Piece and not p.has_meta(&"razor_back")):
			continue
		if p.is_queued_for_deletion() or p.get_world_3d() != c.get_world_3d() or p.mass > float(c.cfg.limit_kg):
			continue
		if p.has_meta(&"cover") or p.has_meta(&"mixed_throw") or p.has_meta(&"volley") or p.collision_layer == 0:
			continue
		if int(p.get_meta(PASSES, 0)) >= int(c.cfg.pass_limit):
			continue
		var gap := p.global_position.distance_to(g.exit)
		if gap < best and Clear.clear(c, g.exit, p.global_position, p):
			best = gap
			chosen = p
	return chosen


static func _clear(c: Node3D, to: Vector3, prop: RigidBody3D) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = SolidPieces.mask()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * (float(c.cfg.cover_m) + 0.12)
	if prop != null:
		query.exclude = [prop.get_rid()]
		for child: Node in prop.get_children():
			if child is CollisionShape3D and child.shape != null:
				var bounds: AABB = child.shape.get_debug_mesh().get_aabb()
				var size: float = bounds.size.length() + 2.0 * (bounds.get_center() + child.position).length()
				if size > 1.48:
					return false
				box.size = box.size.max(Vector3.ONE * size)
	query.shape = box
	query.transform = Transform3D(Basis.IDENTITY, to)
	return c.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## In an empty lane only a loose paving slab over the permanent bedrock
## is allowed. Leave its real tile missing. Bare rock yields nothing.
static func _tile(c: Node3D, g: Dictionary) -> RigidBody3D:
	var at: Vector3 = g.spot
	var ray := PhysicsRayQueryParameters3D.create(at + UP * 0.22, at - UP * 0.37, c.MASK)
	var hit := c.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return null
	var donor := SolidPieces.breakable_of(hit.collider)
	if donor == null or donor.broken or not donor.masonry or donor.node not in c.court.ids("floor") or donor.kind not in Clear.STONES:
		return null
	donor.away()
	var p := RigidBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.85, 0.68) * float(c.cfg.cover_m)
	cs.shape = box
	p.add_child(cs)
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = c.MASK
	p.mass = float(c.cfg.prop_kg)
	p.angular_damp = 3.6
	c.add_child(p)
	p.global_position = at
	c._stone = p
	c._stone_end = c.age + float(c.cfg.cover_s)
	c.note("tile", at)
	return p


static func take(c: Node3D, g: Dictionary) -> void:
	if not c.arrival.is_finite():
		return
	var to: Vector3 = c.arrival + UP * 0.89
	var p := _nearest(c, g)
	if not _clear(c, to, p):
		c.note("blocked", to)
		return
	if p == null:
		p = _tile(c, g)
	if p == null:
		c.note("empty", g.spot)
		return
	c.note("lifted", p.global_position)
	p.set_meta(PASSES, int(p.get_meta(PASSES, 0)) + 1)
	p.freeze = false
	if p is Breakable.Piece:
		p.still = 0.0
		p.age = 0.0
		p.set_physics_process(true)
		if is_instance_valid(Debris.current) and not Debris.current.live.has(p):
			Debris.current.live.append(p)
	p.sleeping = false
	p.global_position = to
	p.linear_velocity = Vector3.DOWN * 0.61
	p.angular_velocity *= 0.15
	c.note("cover", p)
	c.cue("chunk_rise", g.exit)
	c.cue("rock_knock", to)
	c.splash(to, UP, 16, 2.87, 0.054, c.Art.WAKE)
