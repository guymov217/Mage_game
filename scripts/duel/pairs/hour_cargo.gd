extends RefCounted
## One owner for real rubble and incoming projectiles. Never replace the
## source model or leave a sleeping object owned by a retired field.
const TAG := &"hour_debris"
const SHOT := &"catcher_hold"
const USED := &"catcher_return"
const UP := Vector3.UP


static func clear(c: Node3D, a: Vector3, b: Vector3, skip: Node = null) -> bool:
	if a.distance_squared_to(b) < 0.0001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(a, b, c.MASK)
	if is_instance_valid(skip) and skip is CollisionObject3D:
		ray.exclude = [(skip as CollisionObject3D).get_rid()]
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func available(c: Node3D, obj: Node) -> bool:
	if not is_instance_valid(obj) or not obj is Breakable.Piece or obj.is_queued_for_deletion() or not obj.is_inside_tree():
		return false
	var b := obj as Breakable.Piece
	if b.get_world_3d() != c.get_world_3d() or not b.is_in_group(&"ammo") or b.mass > 14.0 or b.mass <= 0.0:
		return false
	if float(b.get_meta(USED, -1.0)) > RuneTrap.clock():
		return false
	for key: StringName in [TAG, SHOT, &"cover", &"mixed_throw", &"volley", &"water_globe", &"scrapwind_owner", &"cold_sliver"]:
		if b.has_meta(key):
			return false
	return true


static func adopt(c: Node3D, b: Breakable.Piece) -> Dictionary:
	if not available(c, b):
		return {}
	var saved := {"body": b, "mass": b.mass, "layer": b.collision_layer, "mask": b.collision_mask,
		"v": b.linear_velocity, "rot": b.angular_velocity, "where": b.global_position,
		"shot": false, "born": c.age, "base": b.global_transform}
	b.remove_from_group(&"ammo")
	b.set_meta(TAG, c.get_instance_id())
	b.collision_mask = 0
	b.collision_layer = 0
	b.freeze = true
	b.set_physics_process(false)
	return saved


static func live(c: Node3D, e: Dictionary) -> bool:
	if e.shot:
		var p: SolidPieces.Piece = e.body
		return p != null and p.state == SolidPieces.FLY and p.has_meta(SHOT) and p.get_meta(SHOT) == c
	var b: Breakable.Piece = e.body if is_instance_valid(e.body) else null
	return b != null and not b.is_queued_for_deletion() and b.get_meta(TAG, 0) == c.get_instance_id()


static func move(c: Node3D, e: Dictionary, at: Vector3) -> bool:
	if not live(c, e) or not at.is_finite() or not clear(c, e.where, at, null if e.shot else e.body):
		return false
	e.where = at
	if e.shot:
		e.body.prev = e.body.pos
		e.body.pos = at
	else:
		e.body.global_position = at
	return true


static func drop(c: Node3D, e: Dictionary, v: Vector3) -> void:
	if e.shot:
		var p: SolidPieces.Piece = e.body
		if p == null or not p.has_meta(SHOT) or p.get_meta(SHOT) != c:
			return
		p.remove_meta(SHOT)
		if p.state != SolidPieces.FLY:
			return
		p.vel = v
		p.clash = e.clash
		p.g = e.g
		p.basis = SolidPieces.basis_fwd(v) if not v.is_zero_approx() else e.basis
		p.prev_basis = p.basis
		return
	if not live(c, e):
		return
	var b: Breakable.Piece = e.body
	b.remove_meta(TAG)
	b.collision_layer = e.layer
	b.collision_mask = e.mask
	b.age = 0.0
	b.still = 0.0
	b.freeze = false
	b.sleeping = false
	b.linear_velocity = v
	b.angular_velocity = e.rot + UP * 1.74
	b.set_physics_process(true)
	if not b.is_in_group(&"ammo"):
		b.add_to_group(&"ammo")


static func catchable(c: Node3D, p: SolidPieces.Piece) -> bool:
	if p.state != SolidPieces.FLY or p.form != "bolt" or p.contacts > 0 or p.ward_hit or not is_instance_valid(p.caster):
		return false
	if p.has_meta(SHOT) or p.has_meta(USED) or p.has_meta(&"water_globe") or p.has_meta(&"mix") or p.has_meta(&"unique_pair"):
		return false
	return p.caster != c.source and not c.friend(p.caster) and p.vel.length() >= 0.14


static func _collect_shots(c: Node3D, q: Dictionary) -> void:
	for p: SolidPieces.Piece in c.court.solid.pieces:
		if c._stock_count >= int(c.cfg.catch_n):
			return
		if not catchable(c, p) or not c.inside(q, p.pos, p.radius):
			continue
		if int(q.single) != 0 and p.caster.get_instance_id() != int(q.single):
			continue
		var e := {"body": p, "shot": true, "v": p.vel, "basis": p.basis, "where": p.pos, "origin": p.pos,
			"g": p.g, "clash": p.clash, "mass": p.mass_kg, "born": c.age, "sender": p.caster}
		p.set_meta(SHOT, c)
		p.clash = false
		p.g = 0.0
		p.vel = Vector3.ZERO
		q.stock.append(e)
		c._stock_count += 1
		c.note("wound_shot", p.id)


static func collect(c: Node3D, q: Dictionary) -> void:
	if c._stock_count >= int(c.cfg.catch_n):
		return
	_collect_shots(c, q)
	for obj: Node in c.get_tree().get_nodes_in_group(&"ammo"):
		if c._stock_count >= int(c.cfg.catch_n):
			break
		if not available(c, obj):
			continue
		var b := obj as Breakable.Piece
		# One cast cannot pitch its own spent stone again on the next
		# scan. Other hands can still collect it as ordinary ammunition.
		if c.is_hand() and c.caught.has(b.get_instance_id()):
			continue
		if not c.inside(q, b.global_position, 0.04, b):
			continue
		var item := adopt(c, b)
		if item.is_empty():
			continue
		if c.is_hand():
			c.caught[b.get_instance_id()] = true
		item.origin = item.where
		q.stock.append(item)
		c._stock_count += 1
		c.note("wound_debris", b.get_instance_id())


static func send(c: Node3D, e: Dictionary, d: Vector3, scale_: float) -> void:
	if not live(c, e):
		return
	if not e.shot:
		drop(c, e, d * float(c.cfg.shard_mps) * scale_)
		return
	var p: SolidPieces.Piece = e.body
	var v := minf((e.v as Vector3).length(), float(c.cfg.shot_mps))
	drop(c, e, d * maxf(0.41, v * scale_))
	# As in Catcher, spend the original payload. A new author receives
	# one governed blunt contact and the return remains wardable.
	p.set_meta(USED, true)
	p.set_meta(&"unique_pair", c)
	p.set_meta(&"school_trial", true)
	p.cast = c.cast_id
	p.owner_id = c.cast_id
	p.caster = c.source
	p.outcome = "returned"
	p.hit_age = -1.0
	p.age = 0.0
	p.heat = 0.0
	p.wet = 0.0
	p.charge = 0.0
	p.hits = p.bounces + 1
	p.kind = "blunt"
	p.can_sever = false
	p.g_after = 0.73
	p.p0 = p.mass_kg * p.vel.length()
	p.on_contact = c.return_hit
	c.thrown.append(p)
	c.note("sent_back", p.id)


static func free_all(c: Node3D, q: Dictionary) -> void:
	for item: Dictionary in q.stock:
		drop(c, item, item.v)
	q.stock.clear()


## A time-reversed or hand-thrown physical object has already passed the world
## sweep. Return the nearest real body part under this short segment per actor.
static func crossed(c: Node, a: Vector3, b: Vector3, pad: float) -> Array:
	var out := []
	for f: Fighter in c.others():
		if not is_instance_valid(f) or not f.alive or DuelDodge.passing(f):
			continue
		var best := {}
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			var frame := p.global_transform
			var inv := frame.affine_inverse()
			var ext := p.half_ext + Vector3.ONE * pad
			var box := AABB(-ext, ext * 2.0)
			var point: Variant = box.intersects_segment(inv * a, inv * b)
			if point is Vector3:
				var at := frame * (point as Vector3).clamp(-p.half_ext, p.half_ext)
				var gap := a.distance_squared_to(at)
				if gap < float(best.get("gap", INF)) and c.sees(a, at):
					best = {"fighter": f, "part": p, "at": at, "gap": gap}
		if not best.is_empty():
			out.append(best)
	out.sort_custom(func(x, y): return x.gap < y.gap)
	return out
