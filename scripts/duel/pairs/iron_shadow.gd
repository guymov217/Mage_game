extends RefCounted
## Store the armour dictionary by identity. A replacement on the same
## limb is another object, even if both are iron and share a model.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")


static func plate(f: Fighter,point: Vector3) -> Dictionary:
	if not is_instance_valid(f) or not f.alive:
		return {}
	var best := {}
	var gap := INF
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.has_meta(&"ord_rubber_carom"):
			continue
		var m := p.global_position.distance_squared_to(point)
		if m>=gap:
			continue
		for ad: Dictionary in p.get_meta(&"armor",[]):
			if ad.mat not in Iron.METAL or not 1 in ad.on or Fighter._cosmetic(ad.id):
				continue
			if not is_instance_valid(ad.node) or ad.node.is_queued_for_deletion():
				continue
			gap = m
			best = {"ad":ad,"p":p,"f":f,"id":f.get_instance_id()}
			break
	return best


static func live(q: Dictionary) -> bool:
	if q.is_empty() or not is_instance_valid(q.f) or not q.f.alive or not is_instance_valid(q.p) or q.p.fighter!=q.f:
		return false
	if q.p.severed or q.p.missing or q.p.has_meta(&"ord_rubber_carom") or not is_instance_valid(q.ad.node) or q.ad.node.is_queued_for_deletion():
		return false
	for ad: Dictionary in q.p.get_meta(&"armor",[]):
		if is_same(ad,q.ad):
			return ad.mat in Iron.METAL and 1 in ad.on
	return false


static func iron(p: SolidPieces.Piece) -> bool:
	return p.in_flight() and not p.has_meta(&"lightning_bent") and (p.school=="metal" or p.mat.begins_with("metal") or p.has_meta(&"iron_edge"))
