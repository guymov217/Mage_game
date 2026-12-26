extends RefCounted
## Pick only loose stone in the same room. Never dismantle standing props,
## sunk debris, a heap or a fallen column used as cover.
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const STONES := ["stone","slate","marble","plaster","earth"]


static func clear(c: Node3D, a: Vector3, b: Vector3, donor: RigidBody3D = null) -> bool:
	if a.distance_squared_to(b) < 0.0001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(a,b,MASK)
	ray.hit_from_inside = true
	if is_instance_valid(donor):
		ray.exclude = [donor.get_rid()]
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func gather(c: Node3D, at: Vector3, reach: float, limit: int) -> Array[Dictionary]:
	var options: Array[Dictionary] = []
	for other: Variant in c.home.casts:
		if not is_instance_valid(other) or other == c or other.retired or other.is_queued_for_deletion():
			continue
		if String(other.get_script().resource_path).get_file() not in ["quarry.gd","hailstone.gd"]:
			continue
		for lay: Dictionary in other.laid:
			var spot: Vector3 = lay.at + UP*0.085
			var d := spot.distance_to(at)
			if d <= reach and clear(c,at,spot):
				options.append({"from":spot,"d":d,"weight":1.0,"owner":other,"lay":lay})
	for p in Breakable.pieces:
		if not is_instance_valid(p) or not p is Breakable.Piece or p.is_queued_for_deletion() or not p.is_inside_tree():
			continue
		var piece := p as Breakable.Piece
		if piece.has_meta(&"cover") or piece.has_meta(&"volley") or not piece.is_in_group("ammo") or piece.collision_layer == 0:
			continue
		if piece.get_meta(&"kind","") not in STONES or piece.get_world_3d() != c.get_world_3d() or piece.mass > float(c.cfg.small_kg):
			continue
		var d := piece.global_position.distance_to(at)
		if d <= reach and clear(c,at,piece.global_position,piece):
			options.append({"from":piece.global_position,"d":d,"weight":clampf(sqrt(piece.mass),0.74,1.8),"piece":piece})
	options.sort_custom(func(a,b): return a.d < b.d)
	var picked: Array[Dictionary] = []
	for item: Dictionary in options:
		if picked.size() >= limit:
			break
		if item.has("owner"):
			item.owner.laid.erase(item.lay)
		else:
			var piece: Breakable.Piece = item.piece
			item["saved"] = [piece.freeze,piece.collision_layer,piece.visible,piece.is_physics_processing()]
			piece.set_meta(&"volley",c.get_instance_id())
			piece.remove_from_group("ammo")
			piece.set_physics_process(false)
			piece.freeze = true
			piece.collision_layer = 0
			piece.visible = false
		picked.append(item)
	return picked


## Until a stone actually leaves its hand a cancellation gives it back.
static func finish(item: Dictionary, fired: bool) -> void:
	if item.has("owner"):
		if not fired and is_instance_valid(item.owner) and not item.owner.is_queued_for_deletion():
			item.owner.laid.append(item.lay)
		item.erase("owner")
	if not item.has("piece") or not is_instance_valid(item.piece):
		return
	var p: Breakable.Piece = item.piece
	item.erase("piece")
	if fired:
		p.queue_free()
		return
	p.remove_meta(&"volley")
	p.add_to_group("ammo")
	p.collision_layer = item.saved[1]
	p.visible = item.saved[2]
	p.freeze = item.saved[0]
	p.set_physics_process(item.saved[3])
	if not p.freeze and is_instance_valid(Debris.current) and not Debris.current.live.has(p):
		Debris.current.live.append(p)
