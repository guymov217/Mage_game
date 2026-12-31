extends RefCounted
## A thing of the room for a suite: a solid of its own that holds nothing up. No model: its look is not what is tested.


static func thing(m: DuelMatch, at: Vector3, size := Vector3(0.5, 0.9, 0.5), kind := "wood") -> Breakable:
	var box := BoxShape3D.new()
	box.size = size
	var b := Breakable.make(m.court, "", kind, Vector3(at.x, foot(m, at), at.z), 0.0, box, Vector3.UP * size.y * 0.5, [], {}, false)
	b.has_chunk_model = false
	return b


static func foot(m: DuelMatch, at: Vector3) -> float:
	var h := m.court.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 1.6, at.z), Vector3(at.x, -1.5, at.z), VoxelPart.LAYER_WORLD))
	return h.position.y if not h.is_empty() else 0.0


## A stone wall of the suite's own, across the way +x.
static func wall(m: DuelMatch, at: Vector3, wide := 2.8) -> StaticBody3D:
	var w := StaticBody3D.new()
	w.collision_layer = VoxelPart.LAYER_WORLD
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 2.8, wide)
	s.shape = box
	w.add_child(s)
	m.court.add_child(w)
	w.global_position = Vector3(at.x, 1.4, at.z)
	return w
