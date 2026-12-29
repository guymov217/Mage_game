extends ShapeCast3D
## One reusable probe per attacking summon. A wall, another summon or a
## detached piece must consume the stroke before a fighter behind it.
func mount(parent_node: Node, ignore: PhysicsBody3D, radius: float) -> void:
	enabled = false
	collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	max_results = 1
	var ball := SphereShape3D.new()
	ball.radius = radius
	shape = ball
	parent_node.add_child(self)
	add_exception(ignore)


func first(a: Vector3, b: Vector3) -> Dictionary:
	global_position = a
	# A moving cast can skip the object it starts inside. Test that volume
	# first, including when a shield or a wall appears during the wind-up.
	target_position = Vector3.ZERO
	force_shapecast_update()
	if not is_colliding():
		if a.is_equal_approx(b):
			return {}
		target_position = global_basis.inverse() * (b - a)
		force_shapecast_update()
		if not is_colliding():
			return {}
	var body := get_collider(0) as VoxelPart
	if not is_instance_valid(body):
		return {"blocked":true}
	var p := body.host_part(get_collider_shape(0))
	if not is_instance_valid(p) or p.severed or p.missing or not is_instance_valid(p.fighter):
		return {"blocked":true}
	return {"part":p, "at":get_collision_point(0)}
