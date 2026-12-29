extends "res://scripts/duel/pairs/clutter_hand.gd"
## Lifted clutter travels as one body. Each validated contact breaks
## its own piece off. A late beam can feed the surviving walker.


func hazard(at: Vector3) -> Vector3:
	for node: Variant in walkers:
		if is_instance_valid(node) and not node.dead and node.global_position.distance_to(at)<node.reach+0.47:
			return node.global_position
	return Vector3.INF
