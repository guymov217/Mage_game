extends RefCounted
## The wand picks a conductor, but the actual ray stops at whatever intervenes.
## No damage here. The recipe spends the returned fractions on its own effects.
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")
const Pulse := preload("res://scripts/duel/pairs/pulse_arc.gd")


static func wet(c: Object, f: Fighter) -> bool:
	# Ice on the entry limb insulates even a soaked robe or wet floor.
	# The Shiver cast removes its own token on thaw or retirement.
	if f.has_meta(&"shiver_ice"):
		return false
	if is_instance_valid(Matter.current):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing and float(Matter.current.read(p).wet) > 0.05:
				return true
	if not f is Creature and ClothLayer.on() and ClothLayer.soak_k(f) > 0.06:
		return true
	if not f.in_air():
		for sole: Vector3 in Growth.feet(f):
			if c.home.soaked(sole):
				return true
	return false


static func conductors(c: Node, origin: Vector3) -> Array:
	var options := []
	for f: Fighter in c.others():
		if not f.alive or DuelDodge.passing(f):
			continue
		var soaked := wet(c, f)
		if soaked or Pulse.conductive(c, f):
			var entry: Vector3 = c.skin_at(f, origin)
			if soaked and f.has_meta(&"tear_brow"):
				var tears: Variant = f.get_meta(&"tear_brow")
				if is_instance_valid(tears) and tears.home == c.home:
					entry = tears.arc_entry(f, origin, entry)
			options.append({"at": entry, "f": f, "kind": "wet" if soaked else "metal"})
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.school == "metal" or p.mat.begins_with("metal"):
			options.append({"at": p.pos, "kind": "metal", "piece": p})
	for prop: Breakable in Breakable.all:
		if is_instance_valid(prop) and not prop.broken and prop.kind in Pulse.METALS and prop.is_inside_tree() and prop.get_world_3d() == c.get_world_3d():
			options.append({"at": Growth.box_of(prop).get_center(), "kind": "metal", "prop": prop})
	for trail in c.home._alive():
		if not trail.retired and trail.has_method(&"pyrite_sinks"):
			for sink: Dictionary in trail.pyrite_sinks():
				options.append({"at":sink.at,"kind":"pyrite"})
		if not trail.retired and trail.has_method(&"iron_knots"):
			for knot: Vector3 in trail.iron_knots():
				options.append({"at":knot,"kind":"metal"})
		if not trail.retired and trail.has_method(&"charged_dead"):
			for conductor: Dictionary in trail.charged_dead():
				options.append(conductor)
		if not trail.retired and trail.has_method(&"nearest_drop"):
			var wet_tip: Vector3 = trail.nearest_drop(origin)
			if wet_tip.is_finite():
				options.append({"at":wet_tip, "kind":"pool"})
	for pool: Dictionary in c.home.water_floor.pools:
		if float(pool.chill) <= 0.0:
			options.append({"at": pool.at + Vector3.UP * 0.07, "kind": "pool"})
	return options


static func _exclude(c: Node, previous: Dictionary) -> Array[RID]:
	var skip: Array[RID] = []
	skip.assign(c.home.room.own_rids(c.source.slot))
	var old := previous.get("f") as Fighter
	for f: Fighter in Growth.bodies():
		if f == old or DuelDodge.passing(f):
			for p: VoxelPart in f.parts:
				if is_instance_valid(p):
					skip.append(p.get_rid())
	var prior := previous.get("collider") as CollisionObject3D
	if is_instance_valid(prior) and (previous.get("prop") != null or previous.get("remnant") != null):
		skip.append(prior.get_rid())
	return skip


## How far off the man stands whom the wand points at, up to `reach`: the room's bronze and iron behind him never draw his arc away.
static func _aimed_at(c: Node, a: Vector3, aim: Vector3, reach: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(a, a + aim.normalized() * reach, SolidPieces.mask(), _exclude(c, {}))
	var h: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	var p := h.get("collider") as VoxelPart
	return a.distance_to(h.position) if p != null and is_instance_valid(p.fighter) and c.home.can_hit(p.fighter) else reach


## Pick the nearest visible link. A material prop's own front face is valid.
static func nearest(c: Node, options: Array, a: Vector3, limit: float, aim := Vector3.ZERO, previous := {}) -> Dictionary:
	var best := {}
	var skip := _exclude(c, previous)
	if not previous.is_empty() and aim.is_zero_approx():
		for trail: Node in c.home._alive():
			if not trail.retired and trail.has_method(&"gilt_next"):
				var chosen: Dictionary = trail.gilt_next(c,previous,options,limit)
				if not chosen.is_empty():
					options = [chosen]
					break
	var man := INF if aim.is_zero_approx() else _aimed_at(c, a, aim, limit)
	for point: Dictionary in options:
		var offset: Vector3 = point.at - a
		var gap := offset.length()
		if gap < 0.045 or gap > limit or (gap > man and point.get("prop") != null):
			continue
		if not aim.is_zero_approx() and aim.angle_to(offset) > deg_to_rad(Tuning.f("lightning.seek_cone_deg")):
			continue
		var q := PhysicsRayQueryParameters3D.create(a, point.at, c.MASK, skip)
		var wall: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
		if not wall.is_empty() and (point.get("prop") == null or SolidPieces.breakable_of(wall.collider) != point.prop):
			continue
		best = point
		limit = gap
	return best


static func _end(a: Vector3, at: Vector3, kind: String, obj: Object = null, normal := Vector3.UP) -> Dictionary:
	return {"a": a, "at": at, "kind": kind, "collider": obj, "normal": normal, "k": 1.0, "part": null, "f": null, "prop": null}


## Checks the real segment, including Earth crossing the line before the first body.
## Destination-only links decline an intervening body instead of arcing through it.
static func segment(c: Node, a: Vector3, b: Vector3, previous := {}, toward := {}, exact := false) -> Dictionary:
	var way := a.direction_to(b)
	if way.is_zero_approx():
		return _end(a, a, "miss")
	# A burning surface or the skin of a large creature may coincide exactly
	# with the collision boundary. Probe just inside that nominated surface.
	var end := b + way * 0.06 if toward.has("f") or toward.has("prop") else b
	var q := PhysicsRayQueryParameters3D.create(a, end, SolidPieces.mask(), _exclude(c, previous))
	var h: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = h.get("position", b)
	var stop := GroundArc.stop(c.court, a, at)
	if stop.is_finite():
		c.note("grounded", stop)
		return _end(a, stop, "grounded")
	var dead := toward.get("remnant") as VoxelPart
	if is_instance_valid(dead) and (h.is_empty() or h.collider == dead):
		var relay := _end(a, at, "wet", dead)
		relay["remnant"] = dead
		return relay
	if h.is_empty():
		if toward.has("f") or toward.has("prop"):
			return _end(a, b, "miss")
		return _end(a, b, toward.get("kind", "miss"))
	var p := h.collider as VoxelPart
	if p != null and is_instance_valid(p.fighter) and not p.severed and not p.missing:
		var f := p.fighter as Fighter
		if f == null or f == c.source or not f.alive or not c.home.can_hit(f) or (exact and toward.get("f") != f):
			return _end(a, at, "wall", h.collider, h.normal)
		if c.warded(f, way, at, "lightning"):
			return _end(a, at, "ward", h.collider, h.normal)
		var row := _end(a, at, "wet" if wet(c, f) else "body", h.collider, h.normal)
		row.part = p.host_part(int(h.get("shape", -1)))
		row.f = f
		if is_instance_valid(row.part) and row.part.has_meta(&"ord_rubber_carom"):
			c.note("insulated",at)
			return _end(a,at,"grounded",h.collider,h.normal)
		return row
	var hit := _end(a, at, "ground" if (h.normal as Vector3).y > 0.6 else "wall", h.collider, h.normal)
	var prop := SolidPieces.breakable_of(h.collider)
	if prop != null:
		hit.prop = prop
		if prop.kind in Pulse.METALS:
			hit.kind = "metal"
	return hit


static func shoot(c: Node, origin: Vector3, dir: Vector3, reach: float, links := true) -> Array:
	var pool := conductors(c, origin)
	var target := nearest(c, pool, origin, reach, dir)
	var to := origin + dir.normalized() * reach
	if not target.is_empty():
		to = target.at
		c.note("bent", to)
	var root := segment(c, origin, to, {}, target)
	var path := [root]
	if not links or root.kind not in ["wet", "body", "pool", "metal"]:
		return path
	var current := root
	for i in Tuning.i("lightning.chain_links"):
		# Exclude the whole body, even if the arc met a different limb.
		if current.f != null:
			pool = pool.filter(func(o): return o.get("f") != current.f)
		elif current.prop != null:
			pool = pool.filter(func(o): return o.get("prop") != current.prop)
		else:
			pool.erase(target)
		target = nearest(c, pool, current.at, Tuning.f("lightning.chain_range_m"), Vector3.ZERO, current)
		if target.is_empty():
			break
		current = segment(c, current.at, target.at, current, target, true)
		current.k = Tuning.f("combo.chain_link_share")
		if target.has("gilt") and is_instance_valid(target.gilt):
			current.k *= target.gilt.gilt_gain(c,current,target)
		path.append(current)
		if current.kind not in ["wet", "body", "pool", "metal"]:
			break
		c.note("links", i + 1)
	return path
