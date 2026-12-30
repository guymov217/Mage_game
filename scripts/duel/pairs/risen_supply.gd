extends RefCounted
## A wet floor is a shared resource. Looking up prospective ammunition
## never spends it and the duel bot sees only real marks in reach.
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE


static func stock(host: Node,at: Vector3) -> Array:
	var supply := []
	if not is_instance_valid(host) or not host.is_inside_tree():
		return supply
	var bank: Node = host.get_node_or_null("PairedBlood")
	if not is_instance_valid(bank):
		return supply
	var reach := float(Tuning.value("combo.animation").prop_reach)
	var eye: Vector3 = at+Vector3.UP*0.11
	for mark: Dictionary in bank.pool_marks:
		if float(mark.v)<=0.00001 or bank.age>=float(mark.end):
			continue
		var foot: Vector3 = mark.at
		var dist := foot.distance_to(at)
		if dist>reach:
			continue
		var tip := foot+Vector3.UP*0.23
		var q := PhysicsRayQueryParameters3D.create(eye,tip,MASK)
		if not bank.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		# Lose a pool if the supporting slab was already destroyed.
		q = PhysicsRayQueryParameters3D.create(tip,foot-Vector3.UP*0.17,MASK)
		var ground: Dictionary = bank.get_world_3d().direct_space_state.intersect_ray(q)
		if ground.is_empty() or (ground.normal as Vector3).y<0.57:
			continue
		supply.append({"ord_red_pool":mark,"at":foot,"kind":"blood","kg":float(mark.v),"distance":dist,
			"model":"spilled_blood","k":clampf(0.51+sqrt(float(mark.v))*0.087,0.51,0.74)})
	supply.sort_custom(func(a: Dictionary,b: Dictionary): return a.distance<b.distance)
	return supply


static func nearest(host: Node,at: Vector3) -> Dictionary:
	var a := stock(host,at)
	return {} if a.is_empty() else a.front()
