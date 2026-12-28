extends RefCounted
## Each object has exactly one owner. A dropped, caught or borrowed block
## has no stored damage, pickup ticket, or authority to land a second hit.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const WALL := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
const TIMBER := ["wood", "paper", "straw", "ply", "crate"]


static func item(at: Vector3, kg: float, kind: String, model := "") -> Dictionary:
	return {"at":at, "kg":clampf(kg, 0.21, 7.25), "kind":kind, "model":model}


static func from_throw(p: SolidPieces.Piece) -> Dictionary:
	return item(p.pos, p.mass_kg, p.mat if not p.mat.is_empty() else p.school)


static func pick(c: Node, spot: Vector3, prop: bool) -> Dictionary:
	var best := {}
	var d := Tuning.f("telekinesis.reach")
	var space: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	# Things with an actual mass and a clear line of travel only.
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.state not in [SolidPieces.LOOSE, SolidPieces.REST] or p.energy or p.vel.length() > 1.36 or p.ground and p.state != SolidPieces.REST:
			continue
		if p.has_meta(&"water_globe") or p.has_meta(&"catcher_hold") or p.has_meta(&"hour_debris") or p.get_meta(&"resin_drop", 0) == c.cast_id:
			continue
		var dist := p.pos.distance_to(spot)
		if dist < d and dist > 0.19 and c.sees(spot, p.pos):
			best = from_throw(p)
			best["loose"] = p
			d = dist
	for obj: Variant in Breakable.pieces:
		if not is_instance_valid(obj) or not obj is Breakable.Piece or obj.is_queued_for_deletion() or not obj.is_inside_tree():
			continue
		var bit := obj as Breakable.Piece
		if bit.collision_layer == 0 or not c.court.is_ancestor_of(bit) or not bit.is_in_group("ammo") or bit.has_meta(&"volley") or bit.has_meta(&"cover") or bit.has_meta(&"hour_debris"):
			continue
		if bit.linear_velocity.length() > 1.36 or bit.mass > 14.0:
			continue
		var dist := bit.global_position.distance_to(spot)
		if dist >= d or dist <= 0.19:
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, bit.global_position, WALL, [bit.get_rid()])).is_empty():
			continue
		best = item(bit.global_position, bit.mass, String(bit.get_meta(&"kind", "stone")))
		best["body"] = bit
		d = dist
	# Only the hand-first order can lift intact small wooden props.
	# Leave masonry, supporting structures, vital scenery and cover alone.
	if prop:
		for b: Breakable in Breakable.all:
			if not is_instance_valid(b) or not b.is_inside_tree() or b.is_queued_for_deletion() or b.broken or b.collision_layer == 0:
				continue
			if b.masonry or is_instance_valid(b.structure) or b.has_meta(&"awake_wall") or b.has_meta(&"cover") or not c.court.is_ancestor_of(b) or b.kind != "wood":
				continue
			if not (b.model.contains("crate") or b.model.contains("bench") or b.model.contains("stool") or b.model.contains("box")):
				continue
			var box := preload("res://scripts/duel/pairs/growth.gd").box_of(b)
			var centre := box.get_center()
			var dist := centre.distance_to(spot)
			if dist >= d or box.size.length() > 2.52 or box.size.length() < 0.085:
				continue
			if not space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, centre, WALL, [b.get_rid()])).is_empty():
				continue
			best = item(centre, maxf(2.84, b.litres_total * float(Breakable.KINDS[b.kind].density)), b.kind, b.model)
			best["body"] = b
			d = dist
	if best.has("loose"):
		best.loose.state = SolidPieces.GONE
		best.erase("loose")
	elif best.has("body") and not Stock.take(best):
		return {}
	if not best.is_empty():
		c.note("borrowed", best.at)
	return best


static func slab(c: Node, at: Vector3) -> Dictionary:
	var floor_at: Vector3 = c.ground(at, Tuning.f("telekinesis.reach"))
	if floor_at.is_finite() and at.distance_to(floor_at) <= Tuning.f("telekinesis.reach") and c.sees(at, floor_at + Vector3.UP * 0.064):
		if is_instance_valid(c.home.scar):
			c.home.scar.mark(floor_at, 0.14, "soil")
		c.note("slab", floor_at)
		return item(floor_at + Vector3.UP * 0.096, float(c.cfg.chip_kg), "stone", "slab")
	# A hand can still strike if there is no grippable surface beneath it.
	c.note("palm")
	return item(at, 0.57, "resin")


static func drop(c: Node, obj: Dictionary, at: Vector3) -> void:
	if obj.is_empty() or obj.kind == "resin" or not at.is_finite() or not is_instance_valid(c.court) or not is_instance_valid(c.court.solid) or not is_instance_valid(c.home) or not c.home.live():
		return
	var wood: bool = obj.kind in TIMBER
	var cubes := []
	var tint := Color("94633e") if wood else Color("877d89")
	cubes.append(VoxelShape.cube(Vector3.ZERO, 0.153, tint, 0.0))
	cubes.append(VoxelShape.cube(Vector3(0.048,0.024,-0.073), 0.093, tint.lightened(0.24), 0.0))
	var p: SolidPieces.Piece = c.court.solid.spawn({"school":"earth", "cls":"stone", "form":"bolt", "mat":"stone_pebble", "kind":"blunt",
		"pos":at, "vel":Vector3.DOWN * 0.71, "mass_kg":obj.kg, "size_m":0.17, "cubes":cubes, "can_sever":false, "clash":false})
	if p != null:
		p.state = SolidPieces.LOOSE
		p.hits = p.bounces + 1
		p.set_meta(&"resin_drop", c.cast_id)
		c.note("dropped", p.id)
