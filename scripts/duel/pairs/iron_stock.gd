extends RefCounted
## Alchemy needs whole wood, not salvage, stair treads or structural work.
## The row is a snapshot. Re-check visibility and ownership before take.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")


static func sample(court: Courtyard,from: Vector3,b: Breakable) -> Dictionary:
	if not is_instance_valid(b) or not b.is_inside_tree() or b.kind!="wood" or b.family=="tile" or b.has_meta(&"through_layer") or b.get_meta(&"through",false):
		return {}
	if not Stock._accept(b,false) or not court.is_ancestor_of(b):
		return {}
	var box := Growth.box_of(b)
	var at := box.get_center()
	var gap := at.distance_to(from)
	var config: Dictionary = Tuning.value("combo.animation")
	if gap>float(config.prop_reach) or box.size.length()<0.09 or at.y>from.y+4.2:
		return {}
	var ignore: Array[RID] = [b.get_rid()]
	if gap>0.001:
		var query := PhysicsRayQueryParameters3D.create(from,at,Stock.MASK,ignore)
		if not court.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			return {}
	var litres := b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
	var kg := litres*float(Breakable.KINDS.wood.density)
	var k := clampf(sqrt(kg/float(config.weight_kg)),0.54,1.0)
	return {"body":b,"at":at,"model":b.model,"kg":kg,"k":k,"kind":b.kind,"gap":gap}


static func wood(court: Courtyard,from: Vector3) -> Array:
	var row := []
	for b: Breakable in Breakable.all:
		var item := sample(court,from,b)
		if not item.is_empty():
			row.append(item)
	row.sort_custom(func(left,right):return left.gap<right.gap)
	return row


static func loose_roots(court: Courtyard,from: Vector3) -> Array:
	var rows := []
	for item: Dictionary in wood(court,from):
		var b: Breakable = item.body
		if b.has_meta(&"ord_tk_held") or b.has_meta(&"raised_by") or b.has_meta(&"ord_living_pier"):
			continue
		rows.append(item)
	return rows
