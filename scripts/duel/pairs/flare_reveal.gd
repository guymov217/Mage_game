extends RefCounted
## Revealing a real fighter is scoped to each source, including any
## overlap. No gameplay timer is kept alive by an abandoned light.
const KEY := &"paired_light_reveal"


static func mark(c: Node, f: Fighter) -> void:
	if not is_instance_valid(f):
		return
	if not f.has_meta(KEY):
		f.set_meta(KEY, {})
		f.add_to_group(KEY)
	var casters: Dictionary = f.get_meta(KEY)
	casters[c.get_instance_id()] = weakref(c)


static func clear(c: Node, f: Fighter) -> void:
	if not is_instance_valid(f) or not f.has_meta(KEY):
		return
	var casters: Dictionary = f.get_meta(KEY)
	casters.erase(c.get_instance_id())
	if casters.is_empty():
		f.remove_meta(KEY)
		f.remove_from_group(KEY)


static func marked(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not f.has_meta(KEY):
		return false
	var casters: Dictionary = f.get_meta(KEY)
	for id: int in casters.keys():
		var c := (casters[id] as WeakRef).get_ref() as Node
		if not is_instance_valid(c) or c.is_queued_for_deletion() or not c.is_inside_tree() or c.get("retired") == true:
			casters.erase(id)
	if casters.is_empty():
		f.remove_meta(KEY)
		f.remove_from_group(KEY)
		return false
	return true


static func at_point(cam: MagisterCam, p: Vector3) -> bool:
	if not cam.is_inside_tree() or not cam.get_tree().has_group(KEY):
		return false
	for f: Fighter in cam.get_tree().get_nodes_in_group(KEY):
		if not marked(f) or not is_instance_valid(f.torso) or f.torso.get_world_3d() != cam.get_world_3d():
			continue
		if f.torso.global_position.distance_to(p) < 0.86 or (is_instance_valid(f.head) and f.head.global_position.distance_to(p) < 0.43):
			return true
	return false
