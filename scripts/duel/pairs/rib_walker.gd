extends CharacterBody3D
## A real, breakable summon shared by Backstop and Bellows. Floor,
## wall, and visibility checks ignore only the walker's own frame.
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
var pair: Node3D
var shape: BoxShape3D
var shell: CollisionShape3D
var face := Vector3.FORWARD
var from_bone := Vector3.INF
var hp := 0.0
var born := 0.0
var growth := 0.0
var breath := 0.0
var stride := 0.0
var fist := 0.0
var curl := 0.0
var air := false
var dead := false


func can_stand(cast: Node3D, foot: Vector3) -> bool:
	return clear_path(cast, foot, Vector3.ZERO)


static func clear_path(cast: Node3D, foot: Vector3, motion: Vector3) -> bool:
	if not foot.is_finite():
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.56, 1.75, 0.56)
	q.shape = box
	q.transform = Transform3D(Basis.IDENTITY, foot + UP * 0.91)
	q.collision_mask = MASK | VoxelPart.LAYER_BODY
	var space := cast.get_world_3d().direct_space_state
	if not space.intersect_shape(q, 1).is_empty():
		return false
	if motion.is_zero_approx():
		return true
	q.motion = motion
	var sweep := space.cast_motion(q)
	return not sweep.is_empty() and sweep[0] >= 1.0


func wake(cast: Node3D, foot: Vector3, way: Vector3, origin: Vector3, health: float) -> void:
	pair = cast
	face = way.slide(UP).normalized()
	if face.is_zero_approx():
		face = pair.flat_aim()
	hp = health
	from_bone = origin
	born = pair.age
	shape = BoxShape3D.new()
	shell = CollisionShape3D.new()
	shell.shape = shape
	add_child(shell)
	collision_layer = VoxelPart.LAYER_WORLD
	collision_mask = MASK | VoxelPart.LAYER_BODY
	_height(0.04)
	set_meta(&"raised_by", pair.source.get_instance_id())
	pair.court.add_child(self)
	global_position = foot


func _height(k: float) -> void:
	growth = k
	shape.size = Vector3(0.48, k * 1.71, 0.48)
	shell.position = UP * (shape.size.y * 0.5 + 0.024)


func gap(at: Vector3) -> float:
	return (shell.to_local(at).abs() - shape.size * 0.5).max(Vector3.ZERO).length()


func clear_to(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(global_position + UP * 1.08, at, MASK, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func floor_at(at: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(at + UP * 0.19, at - UP * 0.43, MASK, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position if not hit.is_empty() and hit.normal.y > 0.72 else Vector3.INF


func step(dt: float) -> bool:
	if dead:
		return false
	var age := float(pair.age) - born
	if age >= float(pair.cfg.life_s):
		retire()
		return false
	if growth < 1.0:
		_height(clampf(age / float(pair.cfg.rise_s), 0.04, 1.0))
		return false
	if not air:
		var floor_ := floor_at(global_position)
		if not floor_.is_finite():
			retire()
			return false
		if global_position.y - floor_.y > 0.03:
			move_and_collide(Vector3.DOWN * minf(global_position.y - floor_.y, dt * 3.6))
	return true


func retire() -> void:
	if dead:
		return
	dead = true
	remove_meta(&"raised_by")
	collision_layer = 0
	collision_mask = 0
	queue_free()
	if is_instance_valid(pair) and not pair.is_queued_for_deletion():
		pair.dismiss(self)
