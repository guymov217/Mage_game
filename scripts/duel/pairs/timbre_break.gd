extends RefCounted
## Brittle contacts share a per-cast budget across every puddle or pulse.
## Test the actual closest surface, and never break glass through cover.
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE
const Growth := preload("res://scripts/duel/pairs/growth.gd")
var spent := {}


func _inside(a: Vector3,b: Vector3,r: float,floor_only: bool) -> bool:
	if floor_only:
		return absf(a.y-b.y)<0.33 and (a-b).slide(UP).length()<=r
	return a.distance_to(b)<=r


func strike(c: Node3D,at: Vector3,r: float,floor_only: bool) -> void:
	var cap := int(c.cfg.shatter_n)
	if spent.size()>=cap or not at.is_finite():
		return
	var space := c.get_world_3d().direct_space_state
	for prop: Breakable in Breakable.all.duplicate():
		if not is_instance_valid(prop) or prop.broken or not prop.is_inside_tree() or prop.is_queued_for_deletion() or prop.get_world_3d()!=c.get_world_3d():
			continue
		if prop.kind not in ["ice","glass","crystal"] and not (floor_only and prop.kind in ["pottery","baked_clay"]):
			continue
		var id := prop.get_instance_id()
		var box := Growth.box_of(prop)
		var edge := at.clamp(box.position,box.end)
		if spent.has(id) or not _inside(at,edge,r,floor_only) or (not floor_only and box.size[box.size.min_axis_index()]>0.35):
			continue
		var ray := PhysicsRayQueryParameters3D.create(at,box.get_center(),MASK)
		var hit := space.intersect_ray(ray)
		if not hit.is_empty() and SolidPieces.breakable_of(hit.collider)!=prop:
			continue
		spent[id] = true
		var d := at.direction_to(box.get_center())
		prop.burst_now(edge,c.flat_aim() if d.is_zero_approx() else d,c.budget*0.081)
		c.note("brittle",edge)
		if spent.size()>=cap:
			return
	for other: Node in c.home._alive():
		if other==c or other.retired:
			continue
		if floor_only and "stains" in other and other.stains is Dictionary and other.has_method("take_blow"):
			for mark: Dictionary in other.stains.values():
				if not mark.get("baked",false) or mark.get("fractured",false) or not is_instance_valid(mark.p):
					continue
				var surface: Vector3 = mark.p.to_global(mark.lp)
				if _inside(at,surface,r+float(mark.r),true) and c.sees(at,surface):
					mark.fractured = true
					spent[surface] = true
					c.note("cracked_clay",surface)
					if spent.size()>=cap:
						return
		for point: Vector3 in other.ice_points().duplicate():
			if spent.has(point) or not _inside(at,point,r,floor_only) or not c.sees(at,point-at.direction_to(point)*0.12):
				continue
			spent[point] = true
			other.shatter(point,0.49)
			if "ice" in other and other.ice!=null and other.ice.has_method("melt"):
				other.ice.melt(point,0.49)
			c.note("crack",point)
			if spent.size()>=cap:
				return
