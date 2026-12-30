extends RefCounted
## Only independent pieces from the same court. A resting chip may
## wake up, but a piece already held by a spell stays with its owner.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const KEY := &"ord_wave_debris"


static func visible(c: Node,p: Breakable.Piece,a: Vector3) -> bool:
	var skip: Array[RID] = [p.get_rid()]
	var ray := PhysicsRayQueryParameters3D.create(a,p.global_position,c.MASK,skip)
	ray.hit_from_inside = true
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func available(c: Node,p: Breakable.Piece) -> bool:
	if p.is_queued_for_deletion() or not p.is_inside_tree() or p.collision_layer==0 or not c.court.is_ancestor_of(p) or p.mass>float(c.cfg.mass_kg):
		return false
	if Stock._busy_piece(p) or p.has_meta(&"ord_grabbed") or p.has_meta(&"ord_woken_prop"):
		return false
	return not p.freeze or (p.freeze_mode==RigidBody3D.FREEZE_MODE_STATIC and (p.still>1.0 or p.age>7.0))


static func candidates(c: Node,a: Vector3,r: float) -> Array:
	var rows := []
	for body: Variant in Breakable.pieces:
		if not is_instance_valid(body) or not body is Breakable.Piece or body.has_meta(KEY):
			continue
		var p: Breakable.Piece = body
		if a.distance_squared_to(p.global_position)>r*r or not available(c,p) or not visible(c,p,a):
			continue
		rows.append(p)
	rows.sort_custom(func(x,y):return a.distance_squared_to(x.global_position)<a.distance_squared_to(y.global_position))
	return rows


static func wake(p: Breakable.Piece) -> void:
	if p.freeze:
		p.freeze = false
		p.set_physics_process(true)
	p.still = 0.0
	p.age = minf(p.age,4.64)
	p.sleeping = false
