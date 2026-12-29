extends RefCounted
## A charge may take a real ice structure. Tiles, sticky attachments,
## occupied furniture and invisible stock never count as a block.
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const MASK := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE


static func nearest(court: Courtyard,from: Vector3) -> Dictionary:
	var tune: Dictionary = Tuning.value("combo.animation")
	var options := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.is_inside_tree() or b.kind!="ice" or b.broken or b.family=="tile":
			continue
		if b.has_meta(&"ice_latch") or not court.is_ancestor_of(b) or b.collision_layer==0:
			continue
		var box := Growth.box_of(b)
		var at := box.get_center()
		var gap := from.distance_to(at)
		if gap>float(tune.prop_reach) or box.get_volume()<0.002:
			continue
		var kg := maxf(0.12,b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0)*float(Breakable.KINDS.ice.density)
		var k := clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0)
		options.append({"body":b,"at":at,"d":gap,"kg":kg,"k":k,"kind":"ice","model":b.model})
	options.sort_custom(func(a,b):return a.d<b.d)
	var world := court.get_world_3d().direct_space_state
	for q: Dictionary in options.slice(0,int(tune.scan_n)):
		var ray := PhysicsRayQueryParameters3D.create(from,q.at,MASK,[q.body.get_rid()])
		if world.intersect_ray(ray).is_empty():
			return q
	return {}


static func release_wall(court: Courtyard,id: int) -> bool:
	var spells := court.get_node_or_null("DuelSpells") as DuelSpells
	if spells==null:
		return false
	for slot: Variant in spells._walls:
		var active: Array = spells._walls[slot]
		for fx: SpellFx in active.duplicate():
			if not is_instance_valid(fx) or not is_instance_valid(fx._wall_brk) or fx._wall_brk.get_instance_id()!=id:
				continue
			active.erase(fx)
			if fx.wall!=null and fx.wall.break_f<0:
				fx.wall.start_break(false,Vector3.ZERO)
			else:
				fx.finish_now()
			return true
	return false
