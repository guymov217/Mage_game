extends RefCounted
## Query only loose, visible matter in this court. A sweep can reach a
## chip beside the ray, never steal through a wall or strip a spell prop.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const MASK := VoxelPart.LAYER_WORLD|Breakable.LAYER_RUBBLE


static func _live(c: Node,item: Node3D) -> bool:
	if not is_instance_valid(item) or item.is_queued_for_deletion() or not c.court.is_ancestor_of(item):
		return false
	for mark: StringName in [&"ord_woken_prop",&"cover",&"volley",&"ord_scavenged",&"awake_wall",&"ord_tk_held",&"raised_by"]:
		if item.has_meta(mark):
			return false
	if item is Breakable.Piece:
		return item.collision_layer!=0 and item.linear_velocity.length()<1.1 and item.get_meta(&"shed_by",-1)!=c.cast_id
	if not item is Breakable or item.model=="" or item.family=="tile" or not Stock._accept(item,false):
		return false
	return true


static func _offer(c: Node,candidates: Array,body: Node3D,a: Vector3,b: Vector3,rad: float) -> void:
	if not _live(c,body):
		return
	var pos := body.global_position
	var name_ := "chip"
	var kind := "wood"
	var kg := 0.0
	if body is Breakable:
		var box := Growth.box_of(body)
		if box.size.length()<0.09:
			return
		pos = box.get_center()
		name_ = body.model
		kind = body.kind
		var volume: float = body.litres_total if body.litres_total>0.0 else box.get_volume()*127.0
		kg = volume*float(Breakable.KINDS[kind].density)
	elif body is Breakable.Piece:
		kind = String(body.get_meta(&"kind","wood"))
		kg = body.mass
	if kg<=0.0 or (not c.pile and kind not in Stock.FUEL):
		return
	var tune: Dictionary = Tuning.value("combo.animation")
	var lane := a if a.is_equal_approx(b) else Geometry3D.get_closest_point_to_segment(pos,a,b)
	var distance := a.distance_to(pos)
	if lane.distance_to(pos)>rad or distance>float(tune.prop_reach) or pos.y>a.y+4.2:
		return
	var query := PhysicsRayQueryParameters3D.create(a,pos,MASK,[body.get_rid()])
	if not c.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	candidates.append({"body":body,"at":pos,"kg":kg,"kind":kind,"model":name_,"d":distance,"k":clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0)})


static func row(c: Node,a: Vector3,b: Vector3,rad: float) -> Array:
	var choices := []
	for body: Breakable in Breakable.all:
		_offer(c,choices,body,a,b,rad)
	var pieces := Breakable.pieces.duplicate()
	for item: Node in c.get_tree().get_nodes_in_group(&"ammo"):
		if item is Breakable.Piece and item not in pieces:
			pieces.append(item)
	for p: Variant in pieces:
		if is_instance_valid(p) and p is Breakable.Piece:
			_offer(c,choices,p,a,b,rad)
	choices.sort_custom(func(x,y):return x.d<y.d)
	return choices


static func take(c: Node,q: Dictionary) -> bool:
	return q.has("body") and _live(c,q.body) and Stock.take(q)


static func shed(c: Node,at: Vector3,d: Vector3,q: Dictionary) -> void:
	if not Debris.room() or not c.is_inside_tree():
		return
	var p := Breakable.Piece.new()
	p.mass = maxf(0.09,float(q.kg))
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD
	p.linear_damp = 0.71
	p.angular_damp = 2.94
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.31,0.17,0.23)*clampf(float(q.k),0.46,1.0)
	shape.shape = box
	p.add_child(shape)
	if DisplayServer.get_name()!="headless":
		var art := VoxelShape.new()
		p.add_child(art)
		var tint := Color("96a7b0") if q.kind in ["stone","iron","metal"] else Color("975f37")
		var out := []
		for i in range(-1,2):
			for j in range(-1,2):
				out.append(VoxelShape.cube(Vector3(0.097*i,0.01,0.073*j)*q.k,0.093*q.k,tint if j else tint.lightened(0.33),0.22))
		art.set_cubes(out)
	p.set_meta(&"kind",q.kind)
	p.set_meta(&"litres",maxf(0.3,float(q.kg)*0.88))
	p.set_meta(&"shed_by",c.cast_id)
	p.set_meta(&"origin_piece",q.id)
	c.court.add_child(p)
	p.global_position = at
	p.linear_velocity = d*1.59+Vector3.UP*1.29
	p.angular_velocity = d.cross(Vector3.UP)*4.7
	p.add_to_group(&"ammo")
	Debris.count(p)
	c.note("loose",p)
