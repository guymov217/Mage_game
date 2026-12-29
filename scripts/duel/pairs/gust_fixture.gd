extends RefCounted
## A mount holds one rest transform and all overlapping live gusts.
## Restore its own local frame even if the wall was moved by combat.
const Lamps := preload("res://scripts/duel/pairs/snuffer_lamps.gd")
const KEY := &"ord_cross_gust"
const UP := Vector3.UP
var options := []
var held := {}


func find(c: Node) -> void:
	if c.court.headless:
		return
	for lamp: Light3D in Lamps.fixtures(c.court):
		if Lamps.mounted(lamp,c.court):
			options.append({"node":lamp,"fire":true})
	for flag: Node3D in c.court.find_children("Banner*","Node3D",true,false):
		options.append({"node":flag,"fire":false})


func _bend(item: Node3D) -> void:
	var mark: Dictionary = item.get_meta(KEY)
	var home: Transform3D = mark.rest
	if mark.forces.is_empty():
		item.transform = home
		item.remove_meta(KEY)
		return
	var way := Vector3.ZERO
	for v: Vector3 in mark.forces.values():
		way += v
	way = item.get_parent_node_3d().global_basis.inverse()*way.limit_length(1.0)
	if mark.fire:
		item.transform = Transform3D(home.basis,home.origin+way*0.119)
	else:
		var pivot := UP*3.74
		var delta := home.basis.inverse()*way
		var axis := delta.cross(UP).normalized()
		if axis.is_zero_approx():
			axis = Vector3.RIGHT
		var bend := Basis(axis,0.124*delta.length())
		item.transform = home*Transform3D(bend,pivot-bend*pivot)


func blow(c: Node,a: Vector3,b: Vector3,r: float,d: Vector3) -> void:
	for row: Dictionary in options:
		if not is_instance_valid(row.node) or not row.node.is_visible_in_tree():
			continue
		var item: Node3D = row.node
		var at := item.global_position if row.fire else item.to_global(Vector3(0,1.95,0.49))
		var near_ := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(at,a,b)
		if at.distance_to(near_)>r+0.53 or not c.sees(near_,at):
			continue
		var id := item.get_instance_id()
		if not item.has_meta(KEY):
			item.set_meta(KEY,{"rest":item.transform,"forces":{},"fire":row.fire})
		var mark: Dictionary = item.get_meta(KEY)
		mark.forces[c.get_instance_id()] = d
		held[id] = {"item":item,"until":c.age+float(c.cfg.cloth_s),"fire":row.fire,"d":d}
		_bend(item)


func release(c: Node,all_now := false) -> void:
	for id: int in held.keys():
		var row: Dictionary = held[id]
		if not all_now and c.age<float(row.until):
			continue
		held.erase(id)
		if not is_instance_valid(row.item) or not row.item.has_meta(KEY):
			continue
		var mark: Dictionary = row.item.get_meta(KEY)
		mark.forces.erase(c.get_instance_id())
		if row.item.is_inside_tree():
			_bend(row.item)
