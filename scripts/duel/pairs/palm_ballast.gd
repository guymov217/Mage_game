extends RefCounted
## Lift only real matter with a clear approach to a fixed overhead point.
## Loose bodies have to be spent first. A carried object is never duplicated.
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const Loose := preload("res://scripts/duel/pairs/loose_measure.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const Cargo := preload("res://scripts/duel/pairs/lime_cargo.gd")
const Plate := preload("res://scripts/duel/pairs/loose_plate.gd")
const UP := Vector3.UP


static func select(c: Node, at: Vector3, apex: Vector3, k: float) -> Dictionary:
	var candidates := []
	var r := float(c.cfg.cargo_m)
	var limit := Tuning.f("combo.hand_size.lift_kg") * float(c.load_k(k))
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or p.vel.length() > 1.35 or p.mass_kg > limit or p.mass_kg <= 0.0:
			continue
		if p.has_meta(&"hour_debris") or p.has_meta(&"water_globe") or p.has_meta(&"catcher_hold") or p.get_meta(&"resin_drop", 0) == c.cast_id:
			continue
		var dist := at.distance_to(p.pos)
		if dist <= r:
			candidates.append({"loose":p,"kind":p.mat,"kg":p.mass_kg,"at":p.pos,"d":dist})
	for node: Node3D in Loose.objects(c):
		if not c.court.is_ancestor_of(node) or node.collision_layer == 0 or node.global_position.distance_to(at) > r + 2.8:
			continue
		var item := {"body":node, "at":node.global_position}
		if node is Breakable.Piece:
			if node.linear_velocity.length() > 1.35:
				continue
			item["kind"] = String(node.get_meta(&"kind", "stone"))
			item["kg"] = node.mass
		elif node is Breakable:
			var box := Growth.box_of(node)
			if box.size.length() > 2.51 or box.size.length() < 0.088:
				continue
			item["at"] = box.get_center()
			item["kind"] = node.kind
			item["kg"] = maxf(2.84, node.litres_total * float(Breakable.KINDS[node.kind].density))
		else:
			continue
		item["d"] = item.at.distance_to(at)
		if float(item.kg) <= limit and float(item.d) <= r:
			candidates.append(item)
	if c.spec.form == "burst":
		candidates.sort_custom(func(a, b): return a.d < b.d)
	else:
		candidates.sort_custom(func(a, b): return a.kg > b.kg)
	var space: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	for item: Dictionary in candidates:
		var except: Array[RID] = []
		if item.has("body"):
			except.append(item.body.get_rid())
		# A clear final descent is not a licence to reach through a
		# neighbouring wall to get a heavier item from behind it.
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at, item.at, Cargo.WALL, except)).is_empty():
			continue
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(item.at, apex, Cargo.WALL, except)).is_empty():
			continue
		if item.has("loose"):
			item.loose.state = SolidPieces.GONE
			item.erase("loose")
		elif not Stock.take(item):
			continue
		return item
	return {}


static func fastening(c: Node, f: Fighter, at: Vector3) -> Dictionary:
	if f is Creature:
		return {}
	var boots: bool = c.spec.form == "rune"
	var best := {}
	var nearest := INF
	var w := f.get_parent() as Wizard
	if not boots and is_instance_valid(w) and is_instance_valid(w.hat) and not w.hat.flown and is_instance_valid(w.hat.mi) and is_instance_valid(f.head) and not f.head.missing and not f.head.severed:
		var crown := f.head.global_position + UP * f.head.half_ext.y
		if c.sees(at, crown):
			best = {"hat":w.hat}
			nearest = at.distance_squared_to(crown)
	var legs := RuneTrap.shins_of(f) if boots else []
	for limb: VoxelPart in f.parts:
		if not is_instance_valid(limb) or limb.missing or limb.severed or (boots and limb not in legs):
			continue
		var local := limb.to_local(at)
		for ad: Dictionary in limb.get_meta(&"armor", []):
			if ad.alive <= 0 or Fighter._cosmetic(ad.id) or ad.has("forge_owner") or not ad.get("anvil", {}).is_empty():
				continue
			for i in ad.on.size():
				if not ad.on[i]:
					continue
				var gap := local.distance_squared_to(ad.pts[i])
				if gap < nearest and c.sees(at, limb.to_global(ad.pts[i])):
					best = {"limb":limb, "ad":ad}
					nearest = gap
	if boots or not best.is_empty():
		return best
	var hand: Caster = c.home.room.hand(f.slot)
	if is_instance_valid(hand) and is_instance_valid(hand.wizard) and hand.wizard.f == f and is_instance_valid(hand.input) and hand.input.drawing:
		return {"ink":hand.input.stroke}
	return {}


static func pinch(c: Node, f: Fighter, best: Dictionary, way: Vector3) -> void:
	if best.has("hat"):
		var w := f.get_parent() as Wizard
		if not is_instance_valid(w) or not is_instance_valid(best.hat) or w.hat != best.hat or w.hat.flown or not is_instance_valid(f.head) or f.head.missing or f.head.severed:
			return
		best.hat.fly()
		c.note("hat")
		return
	if best.has("ad"):
		var limb: VoxelPart = best.limb if is_instance_valid(best.limb) else null
		if limb == null or limb.fighter != f or limb.missing or limb.severed or best.ad.alive <= 0:
			return
		if best.ad.has("forge_owner") or not best.ad.get("anvil", {}).is_empty():
			return
		var worn: Array = limb.get_meta(&"armor", [])
		if not worn.any(func(a): return is_same(a, best.ad)):
			return
		var plate := Plate.new()
		if plate.drop(c, f, best.limb, best.ad, way):
			c.note("unbuckled", plate)
			c.cue("brand_clang", plate.global_position)
		else:
			plate.free()
		return
	if not best.has("ink"):
		return
	var hand: Caster = c.home.room.hand(f.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.wizard) or hand.wizard.f != f or not is_instance_valid(hand.input) or not hand.input.drawing:
		return
	var ink := hand.input.stroke
	if ink != null and ink == best.ink and not ink.has_meta(&"pinched_once"):
		ink.set_meta(&"pinched_once", true)
		ink.set_meta(&"palm_kink", deg_to_rad(Tuning.f("combo.hand_size.kink_deg")) * (-1.0 if ink.hand == Stroke.Hand.LEFT else 1.0))
		c.note("pinched")
