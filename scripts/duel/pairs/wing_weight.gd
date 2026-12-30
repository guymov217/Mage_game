extends RefCounted
## Only the weightless Chaos body checks this before the native lift.
## A fixed grip still admits the original physical entry impact.
static func anchored(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or f.torso.freeze:
		return true
	for record: Variant in [f.holding,f.held_item]:
		if not record is Dictionary:
			continue
		for key: String in ["target","part","node"]:
			var b: Variant = record.get(key)
			if not b is Object or not is_instance_valid(b) or not b is Node3D or b.is_queued_for_deletion() or not b.is_inside_tree():
				continue
			if b.get_world_3d()!=f.torso.get_world_3d():
				continue
			if b is Breakable:
				var wall := b as Breakable
				if wall.broken or wall.collision_layer==0 or not is_instance_valid(wall.whole_shape) or wall.whole_shape.disabled:
					continue
				# A stale grip on distant scenery is not a brace. Measure to
				# the collider face so a long railing still works at either end.
				var shape := wall.whole_shape.shape as BoxShape3D
				if shape!=null:
					var local := wall.whole_shape.to_local(f.torso.global_position)
					var half := shape.size*0.5
					if local.distance_to(local.clamp(-half,half))>f.S*1.59:
						continue
			if b is StaticBody3D or (b is RigidBody3D and b.freeze) or b.get_meta(&"fixed",false):
				return true
	return false


static func factor(c: Node,f: Fighter) -> float:
	if c.get_meta(&"rolled_receipt","")!="chaos+levitation":
		return 1.0
	if anchored(f):
		c.note("anchored",f.get_instance_id() if is_instance_valid(f) else 0)
		return 0.0
	if f!=c.source and c.other_gust(f):
		return 0.0
	var lift_scale := 1.0/(1.0+maxf(0.0,f.armor_weight())*Tuning.f("combo.chaos.lev_armour_k"))
	c.note("load_factor",lift_scale)
	return lift_scale
