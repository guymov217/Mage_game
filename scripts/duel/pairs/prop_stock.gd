extends RefCounted
## Only real pieces and removable objects in this yard. Scan once per
## release, never chase a moving target or reserve a piece for a bot.
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const ROCK := ["stone", "slate", "marble"]
const FUEL := ["wood", "paper", "straw", "iron", "bronze"]
const BLOCK := ["ashlar", "voussoir", "keystone", "drum", "column", "lintel", "spandrel", "parapet", "baluster", "arch", "pier"]
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE


# LooseMeasure lends real hulls to other casts. The reader and the
# eventual pickup both need a current, unclaimed piece in this yard.
static func _busy_piece(b: Node) -> bool:
	for tag: StringName in [&"ord_loose_measure", &"cover", &"volley", &"hour_debris", &"catcher_hold", &"mixed_throw", &"water_globe", &"cold_sliver", &"scrapwind_owner", &"awake_wall", &"ord_clear_pane", &"ord_woken_prop", &"ord_scavenged", &"whole_hold"]:
		if b.has_meta(tag):
			return true
	return false


static func _accept(b: Breakable, stone: bool) -> bool:
	if b.broken or b.collision_layer == 0 or b.is_queued_for_deletion() or _busy_piece(b):
		return false
	if stone:
		if b.kind not in ROCK:
			return false
		if b.masonry:
			return b.family in BLOCK and b.carrying and (not is_instance_valid(b.structure) or b.node < 0 or b.structure.state[b.node] == Structure.SLEEP)
		return b.model.contains("column") or b.model.contains("wall") or b.model.contains("arch")
	return not b.masonry and b.kind in FUEL


static func nearest(court: Courtyard, from: Vector3, stone: bool, books := false, gather_m := 0.0, filter_item := Callable()) -> Dictionary:
	var tune: Dictionary = Tuning.value("combo.animation")
	var limit := float(tune.prop_reach)
	var choices := []
	for b: Breakable in Breakable.all:
		if not is_instance_valid(b) or not b.is_inside_tree() or b.family == "tile" or not _accept(b, stone):
			continue
		if b.global_position.distance_to(from) > limit + 4.0 or not court.is_ancestor_of(b):
			continue
		var box := Growth.box_of(b)
		var at := box.get_center()
		var d := at.distance_to(from)
		if d > limit or box.size.length() < 0.09 or at.y > from.y + 4.2:
			continue
		var litres := b.litres_total if b.litres_total > 0.0 else box.get_volume() * 127.0
		var mass := litres * float(Breakable.KINDS[b.kind].density)
		choices.append({"body": b, "at": at, "d": d, "kg": mass, "kind": b.kind, "model": b.model})
	if not stone:
		for p: Variant in Breakable.pieces:
			if not is_instance_valid(p) or not p is Breakable.Piece or not p.is_inside_tree() or p.is_queued_for_deletion():
				continue
			if p.collision_layer == 0 or not court.is_ancestor_of(p) or _busy_piece(p):
				continue
			var kind := String(p.get_meta(&"kind", ""))
			var d := from.distance_to(p.global_position)
			if kind in FUEL and d <= limit and p.linear_velocity.length() < 1.0:
				choices.append({"body": p, "at": p.global_position, "d": d, "kg": p.mass, "kind": kind, "model": "chip"})
	choices.sort_custom(func(a, b): return a.d < b.d)
	var bonus := 0
	var bundle := {}
	if books and not stone:
		# A reachable bound volume goes first. Keep ordinary stock and its
		# line-of-sight allowance as a fallback behind sealed shelves.
		var paper := choices.filter(func(q): return q.model.contains("book") or q.kind=="paper")
		choices = paper.slice(0,int(tune.scan_n))+choices.filter(func(q): return not q.model.contains("book") and q.kind!="paper")
		bonus = mini(paper.size(),int(tune.scan_n))
	var world := court.get_world_3d().direct_space_state
	for item: Dictionary in choices.slice(0, int(tune.scan_n)+bonus):
		# Removing a load-bearing block on the far side of a wall is not allowed.
		var query := PhysicsRayQueryParameters3D.create(from, item.at, MASK, [item.body.get_rid()])
		if world.intersect_ray(query).is_empty():
			if filter_item.is_valid() and not filter_item.call(item):
				continue
			item.k = clampf(sqrt(float(item.kg) / float(tune.weight_kg)), float(tune.min_k), 1.0)
			if gather_m<=0.0:
				return item
			if bundle.is_empty():
				bundle = item
				bundle.pages = []
			elif item.d<=gather_m and (item.kind=="paper" or item.model.contains("book")):
				bundle.pages.append(item)
	return bundle


static func take(item: Dictionary) -> bool:
	if item.is_empty() or not is_instance_valid(item.body) or item.body.is_queued_for_deletion():
		return false
	if _busy_piece(item.body) or item.body.collision_layer == 0:
		return false
	item["id"] = item.body.get_instance_id()
	if item.body is Breakable:
		var b: Breakable = item.body
		if b.broken:
			return false
		# Breakable.away also tells Structure.lost about the exact
		# support removed. Its neighbours fall through their own clock.
		b.away()
	else:
		item.body.collision_layer = 0
		item.body.queue_free()
	item.erase("body")
	return true
