extends RefCounted
## A real fragment goes in and the same fragment comes back out. Travel
## above the target keeps the ordinary ammo lease until first contact.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const UP := Vector3.UP


static func _fits(c: Node, b: Breakable.Piece, at: Vector3) -> bool:
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.collision_mask = c.MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	probe.exclude = [b.get_rid()]
	var ok := false
	for obj: Node in b.get_children():
		if not obj is CollisionShape3D or obj.disabled or obj.shape == null:
			continue
		var shape: Shape3D = obj.shape
		if shape is BoxShape3D:
			if (shape as BoxShape3D).size.length() > 1.18:
				return false
		elif shape is ConvexPolygonShape3D:
			var packed: PackedVector3Array = (shape as ConvexPolygonShape3D).points
			if packed.is_empty():
				return false
			for p: Vector3 in packed:
				if p.length() > 0.67:
					return false
		else:
			return false
		var tr: Transform3D = obj.global_transform
		tr.origin += at - b.global_position
		probe.shape = shape
		probe.transform = tr
		if not c.get_world_3d().direct_space_state.intersect_shape(probe, 1).is_empty():
			return false
		ok = true
	return ok


static func draw(c: Node, q: Dictionary, entry: Vector3, radius: float) -> void:
	var cap := mini(int(c.cfg.piece_n), Tuning.i("duel.loose_pieces_cap"))
	if c.passed_pieces.size() >= cap:
		return
	for item: Node in c.get_tree().get_nodes_in_group(&"ammo"):
		if c.passed_pieces.size() >= cap:
			break
		if not Cargo.available(c, item) or c.passed_pieces.has(item.get_instance_id()):
			continue
		var p := item as Breakable.Piece
		var v := p.global_position - entry
		if absf(v.y) > 0.82 or v.slide(UP).length() > radius or not Cargo.clear(c, entry + UP * 0.21, p.global_position, p):
			continue
		if c.wet and p.linear_velocity.y > 1.4:
			continue
		var i: int = c.passed_pieces.size()
		var edge := Vector3.RIGHT.rotated(UP, i * 2.41)
		var top: Vector3 = q.exit + edge * (0.0 if i == 0 else 0.19)
		if not _fits(c, p, top) or not Cargo.clear(c, top, q.at + UP * 0.5, p):
			continue
		var e := Cargo.adopt(c, p)
		if e.is_empty():
			continue
		e["top"] = top
		e["due"] = float(c.age) + 0.09 + minf(0.41, float(q.stock.size()) * 0.074)
		e["speed"] = 0.92
		e["air"] = false
		e["start"] = p.global_position
		e["inlet"] = entry
		e["park"] = p.global_position
		q.stock.append(e)
		c.passed_pieces[p.get_instance_id()] = true
		c.note("adopted", p)


static func release(c: Node, q: Dictionary, e: Dictionary) -> void:
	q.stock.erase(e)
	if not Cargo.live(c, e):
		return
	var p: Breakable.Piece = e.body
	if not _fits(c, p, e.where):
		if _fits(c, p, e.park):
			p.global_position = e.park
		elif _fits(c, p, e.start):
			p.global_position = e.start
	Cargo.drop(c, e, Vector3.DOWN * (0.81 if e.air else 0.0))
	p.set_meta(Cargo.USED, RuneTrap.clock() + 0.48)
	c.note("loose", p)


static func step(c: Node, q: Dictionary, dt: float) -> void:
	for e: Dictionary in q.stock.duplicate():
		if not Cargo.live(c, e):
			q.stock.erase(e)
			continue
		var p: Breakable.Piece = e.body
		var prev: Vector3 = e.where
		if not e.air:
			if float(c.age) < float(e.due):
				var target: Vector3 = e.inlet + UP * 0.128
				var after := prev.move_toward(target, dt * 7.7)
				if not Cargo.move(c, e, after):
					release(c, q, e)
				continue
			var top: Vector3 = e.top
			if not _fits(c, p, top) or not Cargo.clear(c, top, q.at + UP * 0.52, p):
				release(c, q, e)
				continue
			e.air = true
			p.global_position = top
			e.where = top
			e.park = top
			c.note("outlet", p)
			c.cue("bubble_out" if c.wet else "rock_knock", top)
			continue
		e.speed = minf(7.6, float(e.speed) + dt * 9.8)
		var at := prev - UP * dt * float(e.speed)
		var query := PhysicsRayQueryParameters3D.create(prev, at - UP * 0.065, c.MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE)
		query.exclude = [p.get_rid()]
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			if hit.collider is VoxelPart and not c.wet and c.has_method(&"rain_impact"):
				c.rain_impact(q, e, hit.collider, hit.position)
			release(c, q, e)
		elif at.y < q.at.y + 0.116 or not Cargo.move(c, e, at):
			release(c, q, e)
		elif _fits(c, p, at):
			e.park = at


static func close(c: Node, q: Dictionary) -> void:
	for e: Dictionary in q.stock.duplicate():
		release(c, q, e)
