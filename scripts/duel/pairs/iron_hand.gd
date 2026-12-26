extends RefCounted
## Both orders ask the hand that really cast the spell. A held beam
## follows its own capped aim. A released bolt reads the live crosshair.
const UP := Vector3.UP
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")


static func aim(c: Node) -> Vector3:
	var d: Vector3 = c.flat_aim()
	if not is_instance_valid(c.source) or not c.source.alive or not c.ev.aim_fn.is_valid():
		return d
	var point: Vector3 = c.ev.aim_fn.call()
	var at: Vector3 = c.source.torso.global_position
	var way := (point - at).slide(UP)
	if not point.is_finite() or way.length_squared() < 0.01:
		return d
	return way.normalized()


static func cap(c: Node) -> float:
	return minf(Tuning.f("combo.max_push"), float(c.home.room.limits().dv_mps))


## The inventory is physical. Nothing is taken from a body, a ward,
## an active moving spell or another hand already carrying a piece.
static func take(c: Node) -> float:
	var origin: Vector3 = c.ev.tip
	var limit := Tuning.f("telekinesis.reach")
	var best := {}
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or p.has_meta(&"water_globe"):
			continue
		if p.school != "metal" and not p.mat.begins_with("metal") and not p.has_meta(&"iron_edge"):
			continue
		var gap := p.pos.distance_to(origin)
		if gap < limit and c.sees(origin, p.pos):
			limit = gap
			best = {"piece":p, "kg":p.mass_kg, "at":p.pos}
	for p: Variant in Breakable.pieces:
		if not is_instance_valid(p) or not p is Breakable.Piece or p.is_queued_for_deletion() or not p.is_inside_tree():
			continue
		if not c.court.is_ancestor_of(p) or p.collision_layer == 0 or p.has_meta(&"cover") or p.has_meta(&"volley"):
			continue
		if p.get_meta(&"kind", "") not in ["iron","steel","metal"] or p.linear_velocity.length() > 1.0:
			continue
		var gap: float = origin.distance_to(p.global_position)
		if gap >= limit:
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, p.global_position, c.MASK, [p.get_rid()])
		if c.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			limit = gap
			best = {"body":p, "kg":p.mass, "at":p.global_position}
	var normal := float(c.cfg.iron_kg)
	if best.has("piece"):
		best.piece.state = SolidPieces.GONE
	elif best.has("body") and not Stock.take(best):
		best = {}
	if best.is_empty():
		# Every arena has floor fixings. Pull a nail from the closest
		# exposed surface without tearing away a load-bearing block.
		var at: Vector3 = c.ground(origin, Tuning.f("telekinesis.reach"))
		if not at.is_finite() or not c.sees(origin, at + UP * 0.075):
			c.note("empty_hand")
			return 0.0
		if is_instance_valid(c.home.scar):
			c.home.scar.mark(at, float(c.cfg.scar_r), "soil")
		best = {"kg":normal, "at":at}
		c.note("bracket", at)
	else:
		c.note("reused", best.at)
	c.rips.append({"at":best.at, "to":origin, "born":c.age})
	return clampf(float(best.kg), normal * 0.46, normal * 1.3)


static func release(c: Node, at: Vector3, kg: float, cubes: Array) -> void:
	if not at.is_finite() or not c.home.live() or not is_instance_valid(c.court.solid) or kg <= 0.0:
		return
	var item: SolidPieces.Piece = c.court.solid.spawn({"school":"metal", "cls":"metal", "form":"bolt", "mat":"metal_ingot", "kind":"blunt",
		"pos":at, "vel":Vector3.DOWN * 0.42, "mass_kg":kg, "size_m":0.16, "cubes":cubes, "can_sever":false, "clash":false})
	if item != null:
		item.state = SolidPieces.LOOSE
		item.hits = item.bounces + 1
		item.set_meta(&"iron_edge", true)
		c.note("fallen_iron", item.id)
