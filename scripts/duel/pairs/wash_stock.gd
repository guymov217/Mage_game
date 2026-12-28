extends RefCounted
## Only loose, unheld stock in this room, never the masonry supporting a
## column or a structure's covering rubble. The flow never teleports bodies.
const UP := Vector3.UP
const CLAIM := &"wash_stock"


static func _near(c: Node3D, w: Dictionary, point: Vector3, donor: CollisionObject3D = null) -> bool:
	var delta: Vector3 = point - w.pos
	if absf(delta.y) > float(c.cfg.crest_m) + 0.12 or absf(delta.dot(w.dir)) > float(c.cfg.depth_m) + 0.32:
		return false
	var d: Vector3 = w.dir
	if absf(delta.dot(d.cross(UP))) > float(w.wide):
		return false
	var a: Vector3 = w.pos + UP * 0.28
	if a.distance_squared_to(point) < 0.0001:
		return true
	var ray := PhysicsRayQueryParameters3D.create(a, point, c.MASK)
	if is_instance_valid(donor):
		ray.exclude = [donor.get_rid()]
	return c.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _held(p: RigidBody3D) -> bool:
	if p is Chunk and (is_instance_valid(p.held_on) or is_instance_valid(p.flap_of)):
		return true
	for k: StringName in [&"cover", &"volley", &"frost_lift", &"animated", &"catcher_hold", &"held"]:
		if p.has_meta(k):
			return true
	return false


static func _claim(c: Node, w: Dictionary, p: Object, shot: bool) -> void:
	if p.has_meta(CLAIM) and is_instance_id_valid(int(p.get_meta(CLAIM))):
		return
	var id := p.get_instance_id()
	if c.taken.has(id) or c.taken.size() >= int(c.cfg.loose_limit):
		return
	p.set_meta(CLAIM, c.get_instance_id())
	c.taken[id] = true
	w.gear.append({"p": p, "shot": shot})
	if shot:
		var missile := p as SolidPieces.Piece
		if missile.heat > 0.0:
			missile.heat = 0.0
			c.note("ember_out", id)
		missile.wet = maxf(missile.wet, 0.51)
		missile.state = SolidPieces.LOOSE
		missile.hits = maxi(missile.hits, missile.bounces + 1)
		c.note("ammo", id)
	else:
		var body := p as RigidBody3D
		var fragment := body as Breakable.Piece
		if is_instance_valid(fragment) and fragment.freeze:
			body.freeze = false
			fragment.still = 0.0
			body.set_physics_process(true)
		body.sleeping = false
		c.note("carried", id)


static func _scoop(c: Node3D, w: Dictionary) -> void:
	for p: Variant in Breakable.pieces + Chunk.all:
		if not is_instance_valid(p) or not (p is Breakable.Piece or p is Chunk) or not p.is_inside_tree() or p.is_queued_for_deletion():
			continue
		var body := p as RigidBody3D
		if body.collision_layer == 0 or body.mass > float(c.cfg.stock_kg) or not c.court.is_ancestor_of(body):
			continue
		var fragment := body as Breakable.Piece
		if body.freeze and (fragment == null or fragment.still <= 1.0 or fragment.age >= 6.42):
			continue
		if _held(body) or not _near(c, w, body.global_position, body):
			continue
		_claim(c, w, body, false)
	if not is_instance_valid(SolidPieces.current):
		return
	for p: SolidPieces.Piece in SolidPieces.current.pieces:
		if p.state not in [SolidPieces.LOOSE, SolidPieces.REST] or p.energy or p.fade_s > 0.0 or p.has_meta(&"catcher_hold"):
			continue
		if p.mass_kg <= float(c.cfg.stock_kg) and _near(c, w, p.pos):
			_claim(c, w, p, true)


static func _ashes(c: Node3D, w: Dictionary) -> void:
	if is_instance_valid(Matter.current):
		for s: Dictionary in Matter.current.surface.fires.values():
			if is_instance_valid(s.body) and _near(c, w, s.at, s.body):
				Matter.current.contact_prop(s.body, s.at, "water")
				c.note("extinguished", s.at)
	for other: Variant in c.home.casts:
		if not is_instance_valid(other) or other == c or other.retired or other.is_queued_for_deletion():
			continue
		if other.spec.subject == "fire" or other.spec.payload == "fire":
			other.water(w.pos, minf(float(w.wide), 0.81))
		if other.get_script().resource_path.get_file() != "caltrops.gd":
			continue
		for bed: Dictionary in other.beds:
			if bed.get("swept_by", 0) == c.get_instance_id() or not _near(c, w, bed.at + UP * 0.085):
				continue
			bed.swept_by = c.get_instance_id()
			w.spines.append({"owner": other, "bed": bed})
			c.note("caltrops", bed.at)


static func scan(c: Node3D, w: Dictionary) -> void:
	_scoop(c, w)
	_ashes(c, w)
	var patch: Dictionary = c.home.water_floor.take(w.pos, minf(0.99, float(w.wide)))
	if patch.is_empty():
		return
	# Fold charge and chill into the carried water only once. Travel time
	# is deducted from the original patch's remaining lifetime.
	var old: Dictionary = w.patch
	if not old.is_empty():
		patch.charge = maxf(float(patch.charge), float(old.charge))
		patch.chill = maxf(float(patch.chill), float(old.chill))
		patch.r = maxf(float(patch.r), float(old.r))
		patch.left = maxf(float(patch.left), float(old.left))
	w.patch = patch
	c.note("scooped", patch.at)


static func _unmark(c: Node, item: Dictionary) -> void:
	var p: Object = item.p
	if is_instance_valid(p) and int(p.get_meta(CLAIM, 0)) == c.get_instance_id():
		p.remove_meta(CLAIM)


static func move(c: Node3D, w: Dictionary, dt: float, end := false) -> void:
	if not w.patch.is_empty():
		w.patch.left -= dt
		if float(w.patch.left) <= 0.0:
			w.patch = {}
	for item: Dictionary in w.spines.duplicate():
		var q: Dictionary = item.bed
		if not is_instance_valid(item.owner) or item.owner.retired or item.owner.age >= q.end or q.get("swept_by") != c.get_instance_id() or not item.owner.beds.has(q):
			w.spines.erase(item)
		elif c.sees(q.at + UP * 0.21, w.pos + UP * 0.21):
			q.at = w.pos
		else:
			w.spines.erase(item)
	for item: Dictionary in w.gear.duplicate():
		if not is_instance_valid(item.p):
			w.gear.erase(item)
			continue
		var piece: SolidPieces.Piece = item.p if item.shot else null
		var body: RigidBody3D = null if item.shot else item.p
		if (piece != null and piece.state not in [SolidPieces.LOOSE, SolidPieces.REST]) or (body != null and (body.freeze or body.is_queued_for_deletion() or _held(body))):
			_unmark(c, item)
			w.gear.erase(item)
			continue
		var now := piece.pos if piece != null else body.global_position
		var delta: Vector3 = (w.pos as Vector3) - now
		if delta.length() > float(w.wide) + 1.64:
			_unmark(c, item)
			w.gear.erase(item)
			continue
		var desired := Vector3.ZERO
		if not end:
			var pace := float(c.cfg.glide_mps)
			desired = (w.dir as Vector3) * pace + delta.slide(UP) * 4.3
			desired = desired.limit_length(pace * 1.16)
		var v := piece.vel if piece != null else body.linear_velocity
		var dv := (desired - v.slide(UP)).limit_length(float(c.cfg.drag_mps2) * dt if not end else float(c.cfg.glide_mps) * 1.1)
		if piece != null:
			if not end and piece.state == SolidPieces.REST:
				piece.state = SolidPieces.LOOSE
			piece.vel += dv
		else:
			body.apply_central_impulse(dv * body.mass)
		if end:
			_unmark(c, item)
	if end:
		w.gear.clear()
		w.spines.clear()


static func release(c: Node, w: Dictionary) -> void:
	for item: Dictionary in w.gear:
		if is_instance_valid(item.p):
			_unmark(c, item)
	w.gear.clear()
