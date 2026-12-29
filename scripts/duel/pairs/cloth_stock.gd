extends RefCounted
## A hanging, the same livery on the end walls in a headless duel,
## a fallen scrap, or the caster's own robe. Reserve only after
## securing a summon slot. A wall behind a banner is never consumed.
const KEY := &"ord_woken_prop"
const Loose := preload("res://scripts/duel/pairs/prop_stock.gd")
const UP := Vector3.UP
const Growth := preload("res://scripts/duel/pairs/growth.gd")


static func _offer(c: Node,out: Array,at: Vector3,q: Dictionary) -> void:
	var here: Vector3 = q.at
	if not here.is_finite() or here.distance_to(at)>Tuning.f("combo.cloth_wake.reach_m"):
		return
	if not c.sees(at,here):
		return
	var foot: Vector3 = c.ground(here,5.6)
	if not foot.is_finite() or foot.y>here.y+0.06 or not c.sees(here,foot+UP*0.092):
		return
	q.dist = here.distance_squared_to(at)
	q.foot = foot
	out.append(q)


static func _banners(c: Node,at: Vector3,out: Array) -> void:
	var court: Courtyard = c.court
	if not court.has_node("Dressing"):
		return
	var k := 0
	for frame: Node3D in court.perimeter:
		if absf(frame.position.z)>0.1:
			continue
		for lx: float in [-5.0,5.0]:
			var tag := StringName("ord_woken_banner_%d"%k)
			var label := "Banner%d"%k
			k += 1
			# Match CourtyardDressing._art and the env_banner model's hem.
			var pt := frame.to_global(Vector3(lx,1.61,0.37))
			if frame.has_meta(tag) or pt.distance_to(at)>Tuning.f("combo.cloth_wake.reach_m"):
				continue
			var rider := court.find_child(label,true,false) as Node3D
			if court.headless:
				# A breach where it was attached takes the banner with it.
				var top := frame.to_global(Vector3(lx,3.78,0.38))
				if c.sees(top,top-frame.global_basis.z*0.81):
					continue
			elif not is_instance_valid(rider) or not rider.is_visible_in_tree():
				continue
			_offer(c,out,at,{"at":pt,"owner":frame,"tag":tag,"kind":"banner","node":rider})


static func stock(c: Node,at: Vector3) -> Array:
	var out := []
	if c.spec.form=="imbue":
		var robe := ClothLayer.surface(c.source.torso)
		if robe!=null and robe.live() and not c.source.torso.has_meta(KEY):
			_offer(c,out,at,{"at":c.source.torso.global_position,"owner":c.source.torso,"tag":KEY,"kind":"cloak"})
		return out
	if is_instance_valid(c.court.cloth):
		for scrap: Node3D in c.court.cloth.pieces:
			if not is_instance_valid(scrap) or scrap.is_queued_for_deletion() or scrap.kind!="cloth" or Loose._busy_piece(scrap):
				continue
			if scrap.cells_n<4 or (not scrap.asleep and scrap.linear_velocity.length()>0.41):
				continue
			_offer(c,out,at,{"at":scrap.global_position+UP*0.064,"owner":scrap,"tag":KEY,"kind":"rag"})
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or b.collision_layer == 0 or Loose._busy_piece(b):
			continue
		if not (b.model.begins_with("hub_banner_") or b.model in ["env_banner","curtain","tablecloth"]):
			continue
		if not c.court.is_ancestor_of(b):
			continue
		var box := Growth.box_of(b)
		var centre := box.get_center()
		var edge := centre+centre.direction_to(at).slide(UP).normalized()*(box.size.slide(UP).length()*0.5+0.09)
		_offer(c,out,at,{"at":edge,"owner":b,"tag":KEY,"kind":"hanging"})
	_banners(c,at,out)
	out.sort_custom(func(a,b):return float(a.dist)<float(b.dist))
	return out


static func take(c: Node,q: Dictionary) -> bool:
	var owner: Node = q.owner
	if not is_instance_valid(owner) or owner.is_queued_for_deletion() or owner.has_meta(q.tag):
		return false
	if q.kind in ["hanging","rag"] and Loose._busy_piece(owner):
		return false
	if q.kind=="hanging" and (owner.broken or owner.collision_layer==0):
		return false
	owner.set_meta(q.tag,c.get_instance_id())
	match q.kind:
		"rag":
			c.court.cloth.pieces.erase(owner)
			owner.queue_free()
		"hanging":
			(owner as Breakable).away()
		"banner":
			if is_instance_valid(q.node):
				q.node.hide()
	return true


static func release(c: Node,q: Dictionary) -> void:
	if q.kind=="cloak" and is_instance_valid(q.owner) and q.owner.get_meta(KEY,-1)==c.get_instance_id():
		q.owner.remove_meta(KEY)
