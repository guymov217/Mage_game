extends Node
## Scale the real geometry and solid shapes of one loose object. Nodes
## remain attached to their original actor. No editing shared resources.
## A blocker at restoration delays growth until the old volume is free.
const TAG := &"ord_loose_measure"
const LOAN := &"hour_debris"
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | VoxelPart.LAYER_BODY | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_CORPSE
var ticket := {}


static func available(c: Node3D, node: Node) -> bool:
	if not is_instance_valid(node) or not node.is_inside_tree() or node.is_queued_for_deletion() or not node is Node3D:
		return false
	if (node as Node3D).get_world_3d() != c.get_world_3d() or node.has_meta(TAG):
		return false
	for name_: StringName in [LOAN, &"catcher_hold", &"mixed_throw", &"cover", &"volley", &"water_globe", &"cold_sliver", &"scrapwind_owner", &"awake_wall", &"ord_clear_pane", &"ord_woken_prop", &"ord_scavenged"]:
		if node.has_meta(name_):
			return false
	if node is Breakable.Piece:
		return node.mass > 0.0 and node.mass < 14.1
	if node is Breakable:
		var prop := node as Breakable
		if prop.broken or prop.masonry or prop._assembled or is_instance_valid(prop.structure) or not is_instance_valid(prop.whole_shape):
			return false
		if prop.kind not in ["wood", "paper", "straw", "bronze", "iron"]:
			return false
		var model := String(prop.model).to_lower()
		for token: String in ["crate", "chair", "cask", "barrel", "box", "bench", "stool", "chest", "table"]:
			if model.contains(token):
				return true
	return false


static func objects(c: Node3D) -> Array:
	var found := []
	for b: Variant in Breakable.pieces:
		if is_instance_valid(b) and available(c, b):
			found.append(b)
	for b: Node in c.get_tree().get_nodes_in_group(&"ammo"):
		if available(c, b) and b not in found:
			found.append(b)
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and not b.masonry and available(c, b):
			found.append(b)
	return found


static func _scaled(row: Array, k: float, lift: float) -> Transform3D:
	var basis: Basis = row[1].basis
	var pos: Vector3 = row[1].origin
	return Transform3D(basis.scaled(Vector3.ONE * k), pos * k + UP * lift)


static func _room(b: Node3D, rows: Array, k: float, rise: float, dy := 0.023) -> bool:
	var space := b.get_world_3d().direct_space_state
	for row: Array in rows:
		if not is_instance_valid(row[0]) or not row[0] is CollisionShape3D:
			continue
		var shape := row[0] as CollisionShape3D
		if shape.disabled or shape.shape == null:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.collision_mask = MASK
		query.shape = shape.shape
		query.transform = b.global_transform * _scaled(row, k, rise)
		query.transform = Transform3D(query.transform.basis, query.transform.origin + UP * dy)
		query.exclude = [(b as CollisionObject3D).get_rid()]
		if not space.intersect_shape(query, 1).is_empty():
			return false
	return true


static func change(c: Node3D, b: Node3D, k: float, until: float, carried := false) -> Dictionary:
	if not is_instance_valid(b) or b.has_meta(TAG) or not b.is_inside_tree() or is_equal_approx(k, 1.0):
		return {}
	if not carried and not available(c, b):
		return {}
	var rows := []
	var low := INF
	for child: Node in b.get_children():
		if child is CollisionShape3D:
			var cs := child as CollisionShape3D
			if not is_instance_valid(cs.shape) or cs.disabled or cs.has_meta(&"ord_transmuted_patch") or cs.has_meta(&"keystone_owner"):
				return {}
			var mesh := cs.shape.get_debug_mesh()
			if mesh == null:
				return {}
			var bounds := cs.transform * mesh.get_aabb()
			if bounds.size.length() > 2.89:
				return {}
			low = minf(low, bounds.position.y)
		elif not child is Node3D:
			continue
		rows.append([child, (child as Node3D).transform])
	if low == INF:
		return {}
	var lift := low * (1.0 - k) if b is Breakable else 0.0
	var raise_body := Vector3.ZERO
	if k > 1.0:
		if b is Breakable.Piece and not carried:
			raise_body = UP * minf(0.45, maxf(0.0, -low * (k - 1.0)) + 0.032)
		var old := b.global_position
		if not raise_body.is_zero_approx():
			b.global_position += raise_body
		if not _room(b, rows, k, lift):
			b.global_position = old
			c.note("tight", old)
			return {}
	for row: Array in rows:
		row[0].transform = _scaled(row, k, lift)
	var delta := 0.0
	if b is Breakable.Piece:
		var body := b as Breakable.Piece
		delta = body.mass * clampf(k * k * k - 1.0, -0.61, Tuning.f("size.max_mass_mult") - 1.0)
		body.mass += delta
		if not carried:
			body.freeze = false
			body.sleeping = false
			body.still = 0.0
			body.age = 0.0
			body.set_physics_process(true)
	var ammo := b.is_in_group(&"ammo")
	if ammo:
		b.remove_from_group(&"ammo")
	b.set_meta(TAG, c.get_instance_id())
	c.note("loose", b.get_instance_id())
	return {"body":b, "rows":rows, "k":k, "mass_delta":delta, "end":until, "ammo":ammo, "owner":c.get_instance_id()}


static func valid(q: Dictionary) -> bool:
	return is_instance_valid(q.body) and q.body.is_inside_tree() and not q.body.is_queued_for_deletion() \
		and q.body.get_meta(TAG, 0) == q.owner and not (q.body is Breakable and q.body.broken)


## A loose fragment shrunk in flight can land flat on its *new*
## underside. Its old hull then extends into the floor at this centre.
## Retry no higher than the difference of the current and original
## undersides, in world coordinates even after the fragment has rolled.
static func _stand_up(b: Breakable.Piece, rows: Array) -> bool:
	var now := INF
	var full := INF
	for row: Array in rows:
		if not is_instance_valid(row[0]) or not row[0] is CollisionShape3D:
			continue
		var cs := row[0] as CollisionShape3D
		if cs.disabled or cs.shape == null or cs.get_parent() != b:
			continue
		var hull := cs.shape.get_debug_mesh()
		if hull == null:
			return false
		var box := hull.get_aabb()
		var tiny: AABB = cs.global_transform * box
		var whole: AABB = (b.global_transform * (row[1] as Transform3D)) * box
		now = minf(now, tiny.position.y)
		full = minf(full, whole.position.y)
	if now == INF or full == INF or now <= full:
		return false
	var lift := now - full + 0.012
	# Try the final volume and the small piece's whole path. An elbow,
	# a second floor above it or even a passing crate delays restoration.
	if not _room(b, rows, 1.0, 0.0, lift):
		return false
	var space := b.get_world_3d().direct_space_state
	var supported := false
	for row: Array in rows:
		if not is_instance_valid(row[0]) or not row[0] is CollisionShape3D:
			continue
		var cs := row[0] as CollisionShape3D
		if cs.disabled or cs.shape == null or cs.get_parent() != b:
			continue
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = cs.shape
		query.exclude = [b.get_rid()]
		if not supported:
			query.transform = cs.global_transform.translated(-UP * 0.044)
			query.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
			supported = not space.intersect_shape(query, 1).is_empty()
		query.transform = cs.global_transform
		query.collision_mask = MASK
		query.motion = UP * lift
		var sweep := space.cast_motion(query)
		if sweep.is_empty() or sweep[0] < 1.0:
			return false
	if not supported:
		return false
	b.global_position += UP * lift
	return true


static func _restore(q: Dictionary) -> bool:
	if not valid(q):
		return true
	var b: Node3D = q.body
	if float(q.k) < 1.0 and not _room(b, q.rows, 1.0, 0.0, 0.0 if b is Breakable.Piece else 0.023):
		if not b is Breakable.Piece or not _stand_up(b as Breakable.Piece, q.rows):
			return false
	for row: Array in q.rows:
		if is_instance_valid(row[0]) and row[0].get_parent() == b:
			row[0].transform = row[1]
	if b is Breakable.Piece:
		b.mass = maxf(0.001, float(b.mass) - float(q.mass_delta))
		b.freeze = false
		b.sleeping = false
		b.still = 0.0
		b.age = 0.0
		b.set_physics_process(true)
	b.remove_meta(TAG)
	if q.ammo and not b.is_in_group(&"ammo"):
		b.add_to_group(&"ammo")
	return true


static func finish(q: Dictionary) -> void:
	if _restore(q):
		return
	# This short watcher belongs to the original body, independent of
	# spell retirement. Never force a collision through an occupied gap.
	var watcher := new()
	watcher.ticket = q
	q.body.add_child(watcher)


func _physics_process(_dt: float) -> void:
	if Engine.get_physics_frames() % 10 == 0 and _restore(ticket):
		queue_free()
