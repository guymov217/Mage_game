extends RefCounted
## A real body face per affected fighter. The shape that supports the
## visible skin can belong to the torso while the hit belongs to an arm.
const COVER := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE


static func _contact(body: Object, index: int, at: Vector3) -> Dictionary:
	var raw := body as VoxelPart
	if raw == null or raw.severed or raw.missing or not at.is_finite():
		return {}
	var part := raw.host_part(index)
	var f := part.fighter as Fighter
	if not is_instance_valid(f) or not f.alive or part.missing or part.severed:
		return {}
	return {"part":part, "at":at, "f":f}


static func first(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, target: Fighter) -> Dictionary:
	if a.is_equal_approx(b):
		return {}
	var ray := PhysicsRayQueryParameters3D.create(a, b, COVER | VoxelPart.LAYER_BODY)
	ray.hit_from_inside = true
	var h := space.intersect_ray(ray)
	if h.is_empty():
		return {}
	var touch := _contact(h.collider, int(h.shape), h.position)
	return touch if touch.get("f") == target else {}


## One collision per body, even when several limbs cross the same blade.
## get_rest_info returns the world point on the struck body.
static func overlaps(space: PhysicsDirectSpaceState3D, shape: Shape3D, pose: Transform3D) -> Dictionary:
	var hits := {}
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.transform = pose
	q.collision_mask = VoxelPart.LAYER_BODY
	var ex: Array[RID] = []
	while true:
		q.exclude = ex
		var h := space.get_rest_info(q)
		if h.is_empty() or ex.has(h.rid):
			break
		ex.append(h.rid)
		var touch := _contact(instance_from_id(int(h.collider_id)), int(h.shape), h.point)
		if touch.is_empty():
			continue
		var f: Fighter = touch.f
		hits[f.get_instance_id()] = touch
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and p.get_rid() != h.rid:
				ex.append(p.get_rid())
	return hits


static func wall(space: PhysicsDirectSpaceState3D, w: WallFx, box: BoxShape3D) -> Dictionary:
	var height := float(w.rows) * float(w.P.v)
	if w.break_f >= 0 or height <= 0.0:
		return {}
	box.size = Vector3(float(w.P.L), height, 2.0 * w.face_half())
	return overlaps(space, box, Transform3D(w.basis, w.origin + w.basis.y * (height * 0.5)))
