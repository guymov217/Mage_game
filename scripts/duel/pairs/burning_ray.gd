extends RefCounted
## Trace on release. Clear panes consume distance, not power. A prism divides
## what remains and a real mirror leaf changes the path of the same needle.
const Contacts := preload("res://scripts/duel/pairs/pair_contacts.gd")
const UP := Vector3.UP


static func _clear(c: Node, col: CollisionObject3D, b: Breakable) -> bool:
	if b != null and b.kind == "glass":
		return true
	if col.has_meta(&"arena_id") and is_instance_valid(c.court.relics):
		var i := int(col.get_meta(&"arena_id"))
		return i >= 0 and i < c.court.relics.props.size() and c.court.relics.props[i].kind == "glass"
	return false


## The three visible panes in Mirror Hall have different normals. The wooden
## frame around them still burns. Use the same dimensions as the map.
static func _mirror(b: Breakable, at: Vector3) -> Vector3:
	if b == null or b.model != "hub_mirror":
		return Vector3.ZERO
	var local := b.to_local(at)
	for i: int in [-1, 0, 1]:
		if absf(local.x - i * 0.86) < (0.35 if i == 0 else 0.33) and local.y >= 0.2 and local.y < (2.2 if i == 0 else 1.95):
			return (b.global_basis * Vector3.BACK.rotated(UP, -i * deg_to_rad(20))).normalized()
	return Vector3.ZERO


## The hat and hanging cloth extend beyond collision volumes. Test only
## the finite piece of the ray in front of the first solid thing.
static func _fabric(c: Node, a: Vector3, b: Vector3) -> Dictionary:
	var best := {}
	var d := a.direction_to(b)
	for f: Fighter in c.others():
		if f is Creature or not is_instance_valid(f.head) or f.head.severed or DuelDodge.passing(f):
			continue
		var foot := Geometry3D.get_closest_point_to_segment(f.head.global_position, a, b)
		if foot.distance_to(f.head.global_position) > 0.84 or not ClothLayer.on():
			continue
		var hat := ClothLayer.hat_surface(f)
		if hat == null or hat.hat.flown:
			continue
		var first := a + d * maxf(0.0, a.distance_to(foot) - 0.84)
		var last := a + d * minf(a.distance_to(b), a.distance_to(foot) + 0.84)
		for s in hat.lay.along_segment(hat.mi.to_local(first), hat.mi.to_local(last), hat.lay.fsz * 0.94):
			if hat.opened(s):
				continue
			var point := hat.mi.to_global(hat.lay.pos[s])
			if a.distance_squared_to(point) < a.distance_squared_to(b):
				b = point
				best = {"f": f, "s": s, "at": b}
	for h: Dictionary in c.silk.hangings:
		var mi := h.mi as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		var bounds: AABB = h.bounds
		var point: Variant = bounds.grow(0.014).intersects_segment(mi.to_local(a), mi.to_local(b))
		if point != null:
			b = mi.to_global(point)
			best = {"banner": h, "at": b}
	return best


static func _shadow(c: Node, a: Vector3, b: Vector3, spend := true) -> Dictionary:
	var point := Vector3.INF
	var piece: SolidPieces.Piece
	for area: Dictionary in (c.dark if "dark" in c else []):
		var at := Geometry3D.get_closest_point_to_segment(area.at, a, b)
		if at.distance_to(area.at) <= float(area.r) and a.distance_to(at) < a.distance_to(point):
			point = at
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.school != "shadow" or not p.in_flight():
			continue
		var at := Geometry3D.get_closest_point_to_segment(p.pos, a, b)
		if at.distance_to(p.pos) <= p.radius + Contacts.BEAM_M and a.distance_to(at) < a.distance_to(point) and c.sees(at, p.pos):
			point = at
			piece = p
	# A live moon may stand between the ray and an already detected
	# wisp. Only the nearest blockage takes the pulse. Solid spells
	# never enter this optical path.
	if is_instance_valid(c.home) and c.is_inside_tree() and not a.is_equal_approx(b):
		var best := {}
		for cover: Node in c.home._alive():
			if cover==c or cover.retired or not cover.has_method(&"moon_entry"):
				continue
			var stop: Dictionary = cover.moon_entry(a,b)
			if not stop.is_empty() and a.distance_squared_to(stop.at)<a.distance_squared_to(point):
				point = stop.at
				piece = null
				best = stop
		if spend and not best.is_empty():
			best.cast.absorb_moon(best.gate,float(c.spec.power))
	return {"at": point, "piece": piece}


static func fire(c: Node, from: Vector3, d: Vector3, reach: float, k: float, depth := 0, skip := RID()) -> void:
	if reach < 0.04 or k < 0.024 or d.is_zero_approx():
		return
	d = d.normalized()
	var exclude: Array[RID] = []
	exclude.assign(c.home.room.own_rids(c.source.slot))
	if skip.is_valid():
		exclude.append(skip)
	var lifted := false
	for pane in 8:
		var end := from + d * reach
		var q := PhysicsRayQueryParameters3D.create(from, end, SolidPieces.mask(), exclude)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			end = hit.position
		var soft := _fabric(c, from, end)
		if not soft.is_empty():
			end = soft.at
		var lens := preload("res://scripts/duel/pairs/lens_sink.gd").nearest(c,from,end)
		if not lens.is_empty():
			end = lens.turn
		if not lifted:
			var arch := preload("res://scripts/duel/pairs/light_path.gd").crossing(c, from, end, d)
			if arch.turn.is_finite():
				var early := _shadow(c, from, arch.turn, false)
				if not early.at.is_finite():
					Contacts.light(c, from, arch.turn)
					c.trace(from, arch.turn, k)
					reach -= from.distance_to(arch.turn)
					from = arch.turn
					d = arch.dir
					lifted = true
					c.note("mirage", from)
					continue
		var intercept := _shadow(c, from, end)
		var turn: Vector3 = intercept.at
		Contacts.light(c, from, turn if turn.is_finite() else end)
		if turn.is_finite():
			Contacts.intercept(c, intercept.piece, from, turn)
			c.trace(from, turn, k)
			c.trace(turn, turn + (UP - d * 0.35).normalized() * 0.93, k * 0.55)
			c.note("deflected", turn)
			return
		c.trace(from, end, k)
		if preload("res://scripts/duel/pairs/ruby_socket.gd").redirect(c,from,end,k):
			return
		if not lens.is_empty():
			lens.cast.consume_path(c,lens)
			return
		if soft.has("banner"):
			c.banner(soft.banner, end, d, k)
			return
		if soft.has("f"):
			c.focus(soft.f, soft.f.head, end, d, k, int(soft.s))
			return
		if hit.is_empty():
			return
		var col := hit.collider as CollisionObject3D
		if col == null:
			return
		var p := col as VoxelPart
		if p != null and p.fighter is Fighter:
			c.focus(p.fighter, p, end, d, k)
			return
		var b := SolidPieces.breakable_of(col)
		reach -= from.distance_to(end) + 0.008
		if _clear(c, col, b):
			exclude.append(col.get_rid())
			from = end + d * 0.008
			c.note("through", end)
			if reach < 0.04:
				return
			continue
		var normal := _mirror(b, end)
		if depth < int(c.cfg.depth_max) and not normal.is_zero_approx():
			var out := d.bounce(normal).normalized()
			c.note("reflected", end)
			fire(c, end + out * 0.008, out, reach, k * 0.87, depth + 1, col.get_rid())
		elif depth < int(c.cfg.depth_max) and (col.has_meta(&"pair_ice") or (b != null and b.kind in ["ice", "crystal"])):
			c.note("split", end)
			c.cue("prism_split", end)
			for i: int in [-1, 0, 1]:
				var out := d.rotated(UP, i * deg_to_rad(float(c.cfg.spread_deg)))
				fire(c, end + out * 0.008, out, reach, k / 3.0, depth + 1, col.get_rid())
		elif b != null and b.kind in ["wood", "straw", "paper", "cloth"]:
			c.board(b, end, d, k)
		else:
			c.home.scar.mark(end, 0.126, "char")
			c.note("cover", end)
		return
