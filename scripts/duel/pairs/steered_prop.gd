extends "res://scripts/duel/pairs/clutter_hand.gd"
## A grip lives only while its own furniture remains in contact.
## A destroyed, intercepted or sidestepped prop cannot hold a foe.


func try_pin(body: Walker,f: Fighter) -> bool:
	var id := f.get_instance_id()
	if controlled.has(id) or RuneTrap._roots.has(id) or Knockback.guarded(f):
		return false
	controlled[id] = true
	var span := float(cfg.hold_s)*clampf(home.room.dazes(f),0.0,1.0)
	if span<=0.0 or not RuneTrap.claim_control(f,span):
		return false
	body.pressed = f
	body.pressed_at = age+span
	note("pin",id)
	note("brace",body.origin_id)
	cue("hand_close",body.global_position)
	return true


func hazard(at: Vector3) -> Vector3:
	for node: Variant in walkers:
		if not is_instance_valid(node) or node.dead:
			continue
		var aim: Vector3 = node.global_position+node.axis*1.94
		var near := Geometry3D.get_closest_point_to_segment(at,node.global_position,aim)
		if near.distance_to(at)<node.reach+0.19:
			return near
	return Vector3.INF
