extends RefCounted
## Thin streams use actual world faces and the first surface below.
## A solid can only be born with real footing and empty collision space.
const UP := Vector3.UP
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Mask := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE


static func _space(c: Node, at: Vector3, size: Vector3, ignore_ground := false) -> bool:
	if not at.is_finite():
		return false
	var box := BoxShape3D.new()
	box.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.collision_mask = Path.SOLID
	q.transform = Transform3D(Basis.IDENTITY, at + UP * (size.y * 0.5 + 0.032))
	if not c.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	if ignore_ground:
		return true
	for side: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.ZERO]:
		var foot := Path._floor(c, at + side * size * 0.44)
		if not foot.is_finite() or absf(foot.y - at.y) > 0.085:
			return false
	return true


static func _block(c: Node, at: Vector3, size: Vector3) -> Breakable:
	if not _space(c, at, size) or not c.wall_slot():
		return null
	for item: Dictionary in c.resting:
		if item.at.distance_to(at) < (float(item.size.x) + size.x) * 0.55:
			return null
	var block := BoxShape3D.new()
	block.size = size
	var b := Breakable.make(c, "", "bronze", at, 0.0, block, UP * size.y * 0.5, [], {}, false, float(c.cfg.hp_k))
	c.covers_made += 1
	b.has_chunk_model = false
	b.pid = 75000000 + posmod(int(c.cast_id), 1000000) * 32 + int(c.covers_made)
	b.set_meta(&"bronze_cast", c.get_instance_id())
	return b


static func post(c: Node, g: Dictionary) -> void:
	if c.retired or not c.gates.has(g) or not c.sees(g.at + UP * 0.06, g.exit):
		return
	var size := Vector3(0.34, float(g.high) - 0.04, 0.34)
	var b := _block(c, g.at, size)
	if b == null:
		return
	g.post = b
	b.hit.connect(c.gutter_hit)
	c.note("gutter", b)


static func _actual_support(b: Breakable) -> bool:
	if not is_instance_valid(b.structure) or b.node < 0 or b.family == "tile" or not b.carrying:
		return false
	var graph := b.structure.graph
	if b.node >= graph.size() or b.structure.state[b.node] != Structure.SLEEP:
		return false
	if graph.hung_by[b.node].is_empty() and graph.carries[b.node].is_empty():
		return false
	if not graph.hung_by[b.node].is_empty() and b.kind in ["iron", "bronze", "wood"]:
		return true
	for token: String in ["chain", "bar_", "bars", "gate", "hinge", "bracket", "joist", "pin", "hook", "support"]:
		if token in b.family or token in b.model:
			return true
	return false


static func _melt(c: Node, s: Dictionary) -> void:
	var b: Breakable = s.b if is_instance_valid(s.b) else null
	if b == null or b.broken or b.is_queued_for_deletion() or b.family == "tile" or b.get_meta("tag", "") == "floor" or b.has_meta(&"bronze_cast"):
		return
	if c.strip and _actual_support(b) and not c.once.has("support"):
		# The real support graph decides what loses its last attachment.
		# Ordinary creaking, wake budgets and falling damage still apply.
		c.once.support = true
		b._lost(Structure.CAUSE_BURNT)
		b.collapse(s.start, Vector3.DOWN, Breakable.J_MIN)
		c.note("support", b.node)
		c.cue("stone_burst", s.start)
		return
	if not b.has_chunk_model or s.flat or not b.is_inside_tree() or c.once.has(b.get_instance_id()):
		return
	c.once[b.get_instance_id()] = true
	if not b._assembled:
		if is_instance_valid(b.structure) and b.node >= 0:
			b.structure.unbatch(b.node)
		b._assemble()
	var best := float(s.width)
	var pick := -1
	for i in b._chunks.size():
		var part: Dictionary = b._chunks[i]
		if not part.alive or not is_instance_valid(part.shape) or part.shape.disabled or part.shape.has_meta(&"keystone_owner"):
			continue
		var gap := b.to_global(part.c).distance_to(s.start)
		if gap < best:
			pick = i
			best = gap
	if pick >= 0 and b._alive_count() > 1:
		b.burn_away(pick)
		c.note("face_chunk", pick)


static func stream(c: Node, at: Vector3, normal: Vector3, collider: Object, k: float) -> void:
	if c.retired or c.fronts.size() >= int(c.cfg.max_n) or not at.is_finite():
		return
	var b := SolidPieces.breakable_of(collider) if is_instance_valid(collider) else null
	var axis := normal.slide(UP).normalized()
	var flat := normal.y > 0.78
	if axis.is_zero_approx():
		axis = c.flat_aim()
	var width := Tuning.f("alchemy.disc_m") if c.strip else clampf(float(c.spec.radius_m) * Tuning.f("combo.payload_share"), 0.29, 0.68)
	var head := at + (UP * 0.093 if flat else axis * (0.29 if collider == null else 0.094))
	c.fronts.append({"start":head, "at":head, "n":axis, "b":b, "born":c.age, "due":float(c.age) + float(c.cfg.flare_s),
		"speed":0.0, "flat":flat, "width":width, "k":k, "melted":false, "end":float(c.age) + float(c.cfg.flow_s)})
	c.flash(head, axis)
	c.note("stream", head)


static func spill(c: Node, at: Vector3, dir: Vector3) -> void:
	if not Debris.room() or c.chips >= int(c.cfg.chip_cap) or not at.is_finite():
		return
	var size := Vector3(0.208, 0.106, 0.174)
	var way := dir.slide(UP).normalized()
	if way.is_zero_approx():
		way = c.flat_aim()
	for i: int in [0, 1, -1, 2, -2, 3]:
		var d := way.rotated(UP, TAU * i / 6.0)
		var point := at + d * 0.39 + UP * 0.126
		if not c.sees(at + UP * 0.036, point) or not _space(c, point, size, true):
			continue
		var p := Breakable.Piece.new()
		p.mass = float(c.cfg.slug_kg)
		p.collision_layer = Breakable.LAYER_RUBBLE
		p.collision_mask = VoxelPart.LAYER_WORLD
		p.linear_damp = 0.6
		p.angular_damp = 2.8
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		shape.shape = box
		p.add_child(shape)
		if DisplayServer.get_name() != "headless":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color("b87535")
			mat.roughness = 0.31
			mat.metallic = 0.78
			var mesh := BoxMesh.new()
			mesh.size = size
			mesh.material = mat
			var art := MeshInstance3D.new()
			art.mesh = mesh
			p.add_child(art)
		p.set_meta(&"kind", "bronze")
		p.set_meta(&"litres", 0.24)
		p.set_meta(&"bronze_cast", c.get_instance_id())
		c.court.add_child(p)
		p.global_position = point + UP * (0.032 + size.y * 0.5)
		p.linear_velocity = d * 0.67
		p.angular_velocity = d.cross(UP) * 3.61
		p.add_to_group(&"ammo")
		Debris.count(p)
		c.chips += 1
		c.note("slug", p)
		return


static func _solidify(c: Node, s: Dictionary, cold: bool) -> void:
	c.fronts.erase(s)
	var at: Vector3 = s.at
	c.note("quenched" if cold else "set", at)
	c.cue("steam_hiss" if cold else "rock_knock", at)
	if c.strip:
		spill(c, at, s.n)
		return
	# Water arrests the flow at its current x/z, never high in mid-air.
	var size := Vector3(float(c.cfg.chunk_m), float(c.cfg.cover_h), float(c.cfg.chunk_m))
	var shift := float(c.cfg.chunk_m) * 0.51 + 0.052
	var start: Vector3 = at + (Vector3.ZERO if s.flat else (s.n as Vector3) * shift)
	var foot: Vector3 = c.ground(start + UP * 0.061, float(c.cfg.drop_m))
	if foot.is_finite() and c.resting.size() < int(c.cfg.cover_n) and c.sees(start + UP * 0.04, foot + UP * 0.09):
		var b := _block(c, foot, size)
		if b != null:
			c.resting.append({"at":foot, "size":size, "b":b, "born":c.age, "end":float(c.age) + float(c.cfg.cover_s)})
			c.note("cover", b)
			return
	# No support or no room for the solid. Never build inside a body.
	spill(c, at, s.n)


static func flow(c: Node, dt: float, read: bool) -> void:
	for s: Dictionary in c.fronts.duplicate():
		if c.age < float(s.due):
			continue
		if not s.melted:
			s.melted = true
			_melt(c, s)
		var old: Vector3 = s.at
		s.speed = minf(float(c.cfg.down_mps), float(s.speed) + dt * 9.81)
		var to: Vector3 = old - UP * (float(s.speed) * dt)
		var ray := PhysicsRayQueryParameters3D.create(old + UP * 0.012, to - UP * 0.041, Mask)
		ray.hit_from_inside = true
		var stop: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(ray)
		s.at = to if stop.is_empty() else stop.position + UP * 0.046
		if read or not stop.is_empty() or s.flat:
			var radius := minf(0.69, float(s.width)) if not s.flat else float(s.width)
			for f: Fighter in c.others():
				if not c.eligible(f) or c.struck.has(f.get_instance_id()):
					continue
				var p: VoxelPart = c.brushes(f, s.at, radius)
				if is_instance_valid(p):
					var point: Vector3 = c._face(p, s.at)
					if c.sees(s.at, point):
						c.impact(f, p, point, s.n - UP * 0.37, float(s.k) * 0.71)
		if not stop.is_empty() or s.flat:
			_solidify(c, s, false)
		elif c.age >= float(s.end):
			c.fronts.erase(s)
			spill(c, s.at, s.n)
	for row: Dictionary in c.resting.duplicate():
		if not is_instance_valid(row.b) or row.b.broken or row.b.is_queued_for_deletion():
			c.resting.erase(row)
		elif c.age >= float(row.end) or not c.wall_slot():
			_remove(c, row)


static func _remove(c: Node, row: Dictionary) -> void:
	if is_instance_valid(row.b):
		row.b.collision_layer = 0
		row.b.queue_free()
	c.resting.erase(row)


static func quench(c: Node, at: Vector3, r: float) -> void:
	for s: Dictionary in c.fronts.duplicate():
		if s.at.distance_to(at) <= r + 0.28 and c.sees(at, s.at):
			_solidify(c, s, true)


static func revert(c: Node, at: Vector3, r: float) -> void:
	for s: Dictionary in c.fronts.duplicate():
		if s.at.distance_to(at) <= r + 0.24 and c.sees(at, s.at):
			c.fronts.erase(s)
			c.note("unmade", at)
	for row: Dictionary in c.resting.duplicate():
		if row.at.distance_to(at) <= r + float(row.size.y):
			_remove(c, row)
			c.note("unmade", at)


static func finish(c: Node) -> void:
	for row: Dictionary in c.resting.duplicate():
		_remove(c, row)
	c.fronts.clear()
