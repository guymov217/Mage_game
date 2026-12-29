extends ShapeCast3D
## One committed hand, shared by the drowned and the burning summons.
## Distances pick a target before the tell. The first swept solid decides
## contact. A mob, bystander or rubble between the bones and the target
## consumes that attempt rather than redirecting the hit.
var palm := Vector3.INF
var done := true
var _start := Vector3.ZERO
var _finish := Vector3.ZERO


func _init() -> void:
	enabled = false
	collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY
	max_results = 1
	shape = SphereShape3D.new()


func draw_back(from: Vector3, to: Vector3, radius := 0.105) -> void:
	(shape as SphereShape3D).radius = radius
	_start = from
	_finish = to
	palm = from
	done = false


func cancel() -> void:
	palm = Vector3.INF
	done = true


func swing(progress: float, target: Fighter) -> Dictionary:
	if done or not is_instance_valid(target) or not target.alive:
		return {}
	var next := _start.lerp(_finish,smoothstep(0.35,1.0,progress))
	var motion := next - palm
	if motion.is_zero_approx():
		return {}
	global_position = palm
	target_position = global_basis.inverse() * motion
	force_shapecast_update()
	if not is_colliding():
		palm = next
		return {}
	done = true
	palm += motion * get_closest_collision_safe_fraction()
	var body := get_collider(0) as VoxelPart
	if not is_instance_valid(body):
		return {}
	var part := body.host_part(get_collider_shape(0))
	if not is_instance_valid(part) or part.fighter != target or part.severed or part.missing or part.is_queued_for_deletion():
		return {}
	var at := get_collision_point(0)
	if not at.is_finite():
		return {}
	return {"part":part,"at":at,"way":motion.normalized()}
