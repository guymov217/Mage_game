extends Node
## A single support, still a Breakable, owns this lease. Uniform transforms
## keep the original fracture cells and all their shapes in the same frame.
## An expanding return waits for space even when the spell no longer exists.
const STAMP := &"ord_stone_course"
const TAG := &"ord_loose_measure"
const MASK := VoxelPart.LAYER_BODY | VoxelPart.LAYER_WORLD | VoxelPart.LAYER_CORPSE | Breakable.LAYER_RUBBLE
const UP := Vector3.UP
var b: Breakable
var base: Transform3D
var bottom := Vector3.ZERO
var original := AABB()
var size_k := 1.0
var factor := 1.0
var cleanup := false
var ticket := 0
var pushed := {}
var next := 0.0


static func solid(c: Node3D, prop: Breakable) -> bool:
	if not is_instance_valid(prop) or not prop.is_inside_tree() or prop.is_queued_for_deletion() or prop.broken or prop.has_meta(TAG):
		return false
	if prop.kind not in ["earth","marble","stone"] or prop.get_world_3d() != c.get_world_3d() or not prop.has_chunk_model:
		return false
	if prop.has_meta(&"keystone_owner") or prop.has_meta(&"awake_wall") or prop.has_meta(&"ord_clear_pane"):
		return false
	if is_instance_valid(prop.structure) and prop.node >= 0 and prop.structure.state[prop.node] != Structure.SLEEP:
		return false
	var label := String(prop.get_meta(&"tag",""))
	if label.contains("floor") or label.contains("vault") or label.contains("roof") or label.contains("ceiling"):
		return false
	return true


func borrow(c: Node3D, prop: Breakable, k: float, box: AABB) -> bool:
	if not solid(c,prop) or box.size.y < 0.18 or box.size.length() > 6.4 or box.size.length() < 0.28:
		return false
	b = prop
	ticket = c.get_instance_id()
	base = b.global_transform
	original = box
	bottom = box.get_center()
	bottom.y = box.position.y
	factor = k
	b.set_meta(STAMP,self)
	b.set_meta(TAG,ticket)
	b.add_child(self)
	set_physics_process(false)
	if b.masonry and is_instance_valid(b.structure):
		b.structure.unbatch(b.node)
	return true


func valid() -> bool:
	return is_instance_valid(b) and b.is_inside_tree() and not b.is_queued_for_deletion() and not b.broken and b.get_meta(TAG,0)==ticket


func _room(c: Node, k: float) -> bool:
	# Probe a conservative envelope around the actual shapes. A small margin above the original floor
	# avoids treating the floor itself as an obstruction.
	if k <= size_k:
		return true
	var centre := original.get_center()
	var shape := BoxShape3D.new()
	shape.size = (original.size*k-Vector3.ONE*0.023).max(Vector3.ONE*0.01)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform.origin = bottom + (centre-bottom)*k
	query.collision_mask = MASK
	query.exclude = [b.get_rid()]
	var hits := b.get_world_3d().direct_space_state.intersect_shape(query,16)
	var free := true
	for hit: Dictionary in hits:
		var block: Object = hit.collider
		if block is VoxelPart:
			free = false
			if c != null:
				_nudge(c,block)
		elif block is Breakable and b.masonry and block.masonry and block.structure == b.structure:
			# A neighbour already sharing this wall may overlap a swelling
			# joint. Never borrow space from the course above or a doorway.
			var box: AABB = block.global_transform * block.local_box
			if box.end.y > original.position.y+0.03 and (box.position.y >= original.end.y-0.027 or not box.grow(0.035).intersects(original)):
				free = false
		else:
			free = false
	return free


func _nudge(c: Node, part: VoxelPart) -> void:
	var f := part.fighter as Fighter
	if not is_instance_valid(f) or pushed.has(f.get_instance_id()) or not c.eligible(f) or not c.mobile(f):
		return
	pushed[f.get_instance_id()] = true
	var d := (f.torso.global_position - original.get_center()).slide(UP).normalized()
	if d.is_zero_approx() or not c.thing_ahead(f,d,0.45).is_empty() or c.control(f,0.17) <= 0.0:
		return
	c.carry(f,d*1.54,18.2,0.08)
	c.note("eased",f.get_instance_id())


func _resize(k: float) -> void:
	var xf := b.global_transform
	var anchor := xf * (base.affine_inverse()*bottom)
	var next_basis := xf.basis.scaled(Vector3.ONE*(k/size_k))
	b.global_transform = Transform3D(next_basis,anchor - next_basis * (base.affine_inverse()*bottom))
	size_k = k


func advance(c: Node, dt: float) -> void:
	if not valid() or cleanup or is_equal_approx(size_k,factor) or c.age<next:
		return
	var k := move_toward(size_k,factor,dt*float(c.cfg.step_rate))
	if not _room(c,k):
		next = c.age+0.083
		c.note("clearance",b.pid)
		return
	_resize(k)
	c.note("resized",k)


func release() -> void:
	if cleanup:
		return
	cleanup = true
	if valid() and not _room(null,1.0):
		set_physics_process(true)
		return
	_restore()


func _restore() -> void:
	if valid():
		_resize(1.0)
	# A broken chunk can survive for repairs. Do not move its debris,
	# but release our lease unless it was already lent to someone else.
	if is_instance_valid(b) and b.has_meta(STAMP) and b.get_meta(STAMP) == self:
		b.remove_meta(STAMP)
		if b.get_meta(TAG, 0) == ticket:
			b.remove_meta(TAG)
	queue_free()


func _physics_process(_dt: float) -> void:
	if cleanup and Engine.get_physics_frames()%9==0 and (not valid() or _room(null,1.0)):
		_restore()
