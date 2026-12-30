extends RefCounted
## Metal may be a real armoured part, a ferrous wand pin, an exposed
## iron prop, a flying piece, an embedded slug or a cast's magnet.
const Parts := preload("res://scripts/duel/wand_parts.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const METAL := ["iron", "steel", "metal"]
const UP := Vector3.UP


static func iron(c: Node, f: Fighter) -> bool:
	if f is Creature:
		return false
	var hand: Caster = c.home.room.hand(f.slot)
	if not is_instance_valid(hand) or hand.wizard.f != f or hand.ctx == null:
		return false
	if f.has_meta(&"ord_leather_pin"):
		var wrap: Variant = f.get_meta(&"ord_leather_pin")
		if is_instance_valid(wrap) and wrap.soft_wand(f):
			return false
	if hand.ctx.wand_core != "":
		return hand.ctx.wand_core == "iron"
	return Parts.iron_pin(hand.ctx.wand_code)


static func armour(f: Fighter) -> VoxelPart:
	if is_instance_valid(f) and f.has_meta(&"ord_quilt"):
		var quilt: Variant = f.get_meta(&"ord_quilt")
		if is_instance_valid(quilt):
			var part: VoxelPart = quilt.conductor(f)
			if is_instance_valid(part):
				return part
	if is_instance_valid(f) and f.has_meta(&"ord_iron_coat"):
		var patch_owner: Variant = f.get_meta(&"ord_iron_coat")
		if is_instance_valid(patch_owner):
			var worn: VoxelPart = patch_owner.iron_part(f)
			if is_instance_valid(worn):
				return worn
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing:
			for plate: Dictionary in p.get_meta(&"armor", []):
				if plate.mat in METAL and 1 in plate.on:
					return p
	return null


static func targets(c: Node, ignore: Fighter = null) -> Array:
	var list := []
	for f: Fighter in c.others():
		if f == ignore or DuelDodge.passing(f) or (not f is Creature and c.friend(f)):
			continue
		for part: VoxelPart in f.parts:
			if is_instance_valid(part) and not part.missing and not part.severed and part.has_meta(&"ord_bone_pin"):
				list.append({"at":part.global_position,"f":f,"fitting":part})
		var plate := armour(f)
		if plate != null:
			list.append({"at":plate.global_position, "f":f})
		if iron(c, f):
			for side: String in ["L","R"]:
				var w: Weapon = f.weapons.get(side)
				if is_instance_valid(w):
					list.append({"at":w.global_position, "f":f})
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.broken and b.kind in METAL and b.is_inside_tree() and b.get_world_3d() == c.get_world_3d():
			list.append({"at":Growth.box_of(b).get_center(), "prop":b})
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.caster != c.source and (p.school == "metal" or p.has_meta(&"iron_edge") or p.mat.begins_with("metal")):
			list.append({"at":p.pos, "piece":p})
	for other in c.home._alive():
		if not other.retired and other.has_method(&"iron_sites"):
			other.iron_sites(list, ignore)
	return list


static func nearest(c: Node, origin: Vector3, list: Array, limit: float, aim := Vector3.ZERO) -> Vector3:
	var best := Vector3.INF
	for q: Dictionary in list:
		var at: Vector3 = q.at
		var dist := at.distance_to(origin)
		# Broad iron scenery beside the lane used to pull a straight
		# shot away from a wizard. Keep the wider catch for worn pins.
		var align := 0.94 if q.has("prop") else 0.53
		if dist >= limit or dist < 0.07 or (not aim.is_zero_approx() and origin.direction_to(at).dot(aim) < align):
			continue
		var end := at
		if q.has("prop"):
			if not is_instance_valid(q.prop) or q.prop.broken:
				continue
			# Aim at the actual exposed face. A cast travelling to the
			# centre would mistake the iron prop itself for cover.
			var query := PhysicsRayQueryParameters3D.create(origin, at, c.MASK)
			var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				if SolidPieces.breakable_of(hit.collider) != q.prop:
					continue
				end = hit.position + hit.normal * 0.066
		if c.sees(origin, end):
			best = end
			limit = dist
	return best


## Call once per flying iron slug. A shock breaks the lock for good.
static func steer(c: Node, p: SolidPieces.Piece, list: Array, dt: float, turn_deg_s := 51.0) -> bool:
	if p == null or not p.in_flight() or p.vel.length_squared() < 0.01 or p.get_meta(&"lightning_bent", false):
		return false
	# A pinball shot trades magnetic steering for its one bank. A
	# catcher returning that piece under a new pilot is independent.
	if p.get_meta(&"flipper_pilot",0)==c.get_instance_id():
		return false
	var aim := p.vel.normalized()
	var at := nearest(c, p.pos, list, Tuning.f("metal.home_range"), aim)
	if not at.is_finite():
		return false
	var to := p.pos.direction_to(at)
	var axis := aim.cross(to)
	if axis.length_squared() < 0.000001:
		return false
	p.vel = p.vel.rotated(axis.normalized(), minf(aim.angle_to(to), deg_to_rad(turn_deg_s) * dt))
	return true
