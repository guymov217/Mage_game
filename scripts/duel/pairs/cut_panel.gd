extends RefCounted
## A transmutable patch is a list of physical cells on one prop. Never
## erase a load-bearing floor, lease another spell's wound or replace
## an unmodelled wall with a body-sized approximation.
const UP := Vector3.UP
const CLAIM := &"ord_transmuted_patch"


static func _foreign_material(b: Breakable) -> bool:
	for claim: StringName in [&"soft_course", &"stone_scar", &"stone_span", &"bronze_cast"]:
		if b.has_meta(claim):
			return true
	return false


static func live(q: Dictionary) -> bool:
	# Another caster can change this prop during the visible wind-up.
	# A delayed tear may release our old mark, never their new support.
	if not is_instance_valid(q.b) or q.b.broken or q.b.is_queued_for_deletion() or _foreign_material(q.b):
		return false
	if not is_instance_valid(q.shape) or q.shape.disabled or q.shape.is_queued_for_deletion() or q.shape.has_meta(&"keystone_owner"):
		return false
	return q.b.whole_shape == q.shape if q.cell.is_empty() else q.cell.alive and is_instance_valid(q.cell.node) and q.cell.node.get_parent() == q.b._root


static func cut(b: Breakable, at: Vector3, d: Vector3, radius: float, limit: int, strip: bool) -> Array:
	if not is_instance_valid(b) or b.broken or b.is_queued_for_deletion() or limit < 1 or absf(d.y) > 0.88:
		return []
	if _foreign_material(b):
		return []
	if b.has_chunk_model and not b._assembled:
		if is_instance_valid(b.structure) and b.node >= 0:
			b.structure.unbatch(b.node)
		b._assemble()
	var slots := []
	var dir := d.normalized()
	var across := UP.cross(dir).normalized()
	for cell: Dictionary in b._chunks:
		if not cell.alive or not is_instance_valid(cell.node) or not is_instance_valid(cell.shape) or cell.shape.disabled or cell.shape.has_meta(CLAIM):
			continue
		var a := b.to_global(cell.c)
		var v := a - at
		var z := v.dot(dir)
		var gap := v.slide(dir).length()
		if strip:
			gap = Vector2(v.dot(across) * 0.52, v.dot(dir.cross(across)) * 1.42).length()
		if gap < radius and z >= -0.22 and z < radius:
			slots.append({"b":b, "shape":cell.shape, "cell":cell, "at":a, "rank":gap + absf(z) * 0.28, "mesh":cell.node})
	slots.sort_custom(func(a, b0): return a.rank < b0.rank)
	# A single small unchunked standing panel, never a broad floor or
	# an entire building. Structural supports need actual fracture cells.
	if b._chunks.is_empty() and b.structure == null and is_instance_valid(b.whole_shape) and not b.whole_shape.disabled and not b.whole_shape.has_meta(CLAIM):
		var box := b.whole_shape.shape as BoxShape3D
		if box != null and box.size.y >= 0.27 and box.size.length() <= radius * 2.43 and minf(box.size.x, box.size.z) <= radius:
			slots.append({"b":b, "shape":b.whole_shape, "cell":{}, "at":b.whole_shape.global_position, "mesh":b.visual})
	return slots.slice(0, limit)


static func take(c: Node, cells: Array) -> Array:
	var out := []
	for q: Dictionary in cells:
		if not live(q) or q.shape.has_meta(CLAIM):
			continue
		q.shape.set_meta(CLAIM, c)
		out.append(q)
	return out


static func holds(c: Node, q: Dictionary) -> bool:
	return live(q) and q.shape.has_meta(CLAIM) and q.shape.get_meta(CLAIM) == c


static func release(c: Node, cells: Array) -> void:
	for q: Dictionary in cells:
		if is_instance_valid(q.shape) and q.shape.has_meta(CLAIM) and q.shape.get_meta(CLAIM) == c:
			q.shape.remove_meta(CLAIM)


static func remove(c: Node, cells: Array) -> int:
	var count := 0
	var b: Breakable
	for q: Dictionary in cells:
		if not holds(c, q):
			continue
		b = q.b
		# Follow Breakable._chip on a column. A previous removable
		# fragment can have turned this drum into the last support.
		if b.topples:
			if q.cell.is_empty() or b._alive_count() <= 1:
				continue
			q.cell.alive = false
			var keystone := not b._unheld().is_empty()
			q.cell.alive = true
			if keystone:
				continue
		count += 1
		q.shape.remove_meta(CLAIM)
		if q.cell.is_empty():
			b.away()
			return count
		q.cell.alive = false
		q.shape.queue_free()
		q.cell.node.queue_free()
	if count > 0 and is_instance_valid(b) and not b.broken:
		b._let_fall(cells[0].at, Vector3.DOWN, Breakable.J_MIN)
	if count > 0 and is_instance_valid(b) and not b.broken:
		b._check_carry()
		if b._alive_count() == 0:
			b.away()
	return count
