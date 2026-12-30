extends RefCounted
## The real width of the pan counts, not just the origin of its model.
## Never select through a wall, a floor or somebody else's property.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")


static func offer(court: Courtyard,from: Vector3,axis: Vector3,b: Breakable,around := false) -> Dictionary:
	if not is_instance_valid(b) or not b.is_inside_tree() or b.kind not in ["iron","bronze"] or b.family=="tile" or not court.is_ancestor_of(b) or not Stock._accept(b,false):
		return {}
	if b.has_meta(&"through_layer") or b.get_meta(&"through",false) or b.has_meta(&"raised_by") or b.has_meta(&"ord_tk_held"):
		return {}
	var box := Growth.box_of(b)
	var a := box.get_center()
	var reach := float(Tuning.value("combo.animation").prop_reach)
	var gap := from.distance_to(a)
	if gap<0.08 or gap>reach or box.size.length()<0.09:
		return {}
	if not around:
		var aim := axis.slide(Vector3.UP)
		var toward := (a-from).slide(Vector3.UP)
		if aim.is_zero_approx() or toward.is_zero_approx():
			return {}
		var angle := deg_to_rad(Tuning.f("lightning.seek_cone_deg"))
		var extent := minf(0.31,Vector2(box.size.x,box.size.z).length()*0.5)
		if aim.angle_to(toward)>angle+atan2(extent,toward.length()):
			return {}
	var ray := PhysicsRayQueryParameters3D.create(from,a,Stock.MASK,[b.get_rid()])
	if not court.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		return {}
	var volume := b.litres_total if b.litres_total>0.0 else 127.0*box.get_volume()
	var kg := volume*float(Breakable.KINDS[b.kind].density)
	var k := clampf(sqrt(kg/float(Tuning.value("combo.animation").weight_kg)),0.54,1.0)
	return {"body":b,"at":a,"d":gap,"id":b.get_instance_id(),"k":k,"kg":kg,"kind":b.kind,"model":b.model}


static func row(court: Courtyard,from: Vector3,axis: Vector3,around := false) -> Array:
	var found := []
	for b: Breakable in Breakable.all:
		var q := offer(court,from,axis,b,around)
		if not q.is_empty():
			found.append(q)
	found.sort_custom(func(a,b):return a.d<b.d)
	return found
