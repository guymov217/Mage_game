extends RefCounted
## A decorative figure must be independent of the support structure.
## Never detach a wall, shaft, plinth or any support for another part.
const Supply := preload("res://scripts/duel/pairs/clutter_stock.gd")
const Rock := ["stone","marble","clay","slate"]


static func free_figure(b: Breakable) -> bool:
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.kind not in Rock:
		return false
	if b.family in Supply.Stock.BLOCK or b.family in ["tile","wall","plinth","base","basin"]:
		return false
	var id := (b.model+" "+b.family+" "+str(b.name)).to_lower()
	if not (id.contains("statue") or id.contains("urn") or id.contains("figure") or id.contains("gargoyle")):
		return false
	if not is_instance_valid(b.structure) or b.node<0:
		return not b.masonry
	var graph: StructureGraph = b.structure.graph
	if b.node>=graph.size() or graph.alive[b.node]==0 or b.structure.state[b.node]!=Structure.SLEEP or graph.group[b.node]>=0:
		return false
	if b.structure.stack_of[b.node]>=0:
		return false
	for other: int in graph.carries[b.node]:
		if graph.alive[other]!=0:
			return false
	for other: int in graph.hung_by[b.node]:
		if graph.alive[other]!=0:
			return false
	return true


static func eligible(c: Node,b: Breakable) -> bool:
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.collision_layer==0 or not c.court.is_ancestor_of(b):
		return false
	if b.has_meta(&"ord_woken_prop") or b.has_meta(&"awake_wall"):
		return false
	if not c.fiery:
		return free_figure(b)
	return Supply._live(c,b) or (c.spec.form=="raise" and free_figure(b))


static func item(c: Node,b: Breakable) -> Dictionary:
	if not eligible(c,b):
		return {}
	var box := Supply.Growth.box_of(b)
	var volume: float = b.litres_total if b.litres_total>0.0 else box.get_volume()*127.0
	var kg := maxf(0.2,volume*float(Breakable.KINDS[b.kind].density))
	var tune: Dictionary = Tuning.value("combo.animation")
	var k := clampf(sqrt(kg/float(tune.weight_kg)),float(tune.min_k),1.0)
	return {"body":b,"kind":b.kind,"kg":kg,"k":k,"model":b.model,"at":box.get_center(),"foot":box.position.y}


static func near(c: Node,point: Vector3,radius: float) -> Array:
	var choices := []
	for b: Breakable in Breakable.all:
		var q := item(c,b)
		if q.is_empty() or point.distance_to(q.at)>radius:
			continue
		var ray := PhysicsRayQueryParameters3D.create(point,q.at,Supply.MASK,[b.get_rid()])
		if not c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		q.d = point.distance_squared_to(q.at)
		choices.append(q)
	if c.fiery:
		for q: Dictionary in Supply.row(c,point,point,radius):
			if q.body is Breakable.Piece:
				q.d = point.distance_squared_to(q.at)
				q.foot = q.at.y
				choices.append(q)
	choices.sort_custom(func(a,b):return a.d<b.d)
	return choices
