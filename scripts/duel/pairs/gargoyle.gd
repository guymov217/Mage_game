extends "res://scripts/duel/pairs/figure_cast.gd"
## Only a free-standing figure wakes. One forward leap and no chase.


func gust(at: Vector3,r: float) -> void:
	_divert(at,r)


func hazard(at: Vector3) -> Vector3:
	for body: Variant in walkers:
		if not is_instance_valid(body) or body.dead or body.settle:
			continue
		if body.lock.is_finite() and body.lock.distance_to(at)<1.07:
			return body.lock
		var forward: Vector3 = (at-body.global_position).slide(UP)
		if forward.length()<Tuning.f("combo.gargoyle.pounce_m") and body.axis.dot(forward.normalized())>0.72:
			return body.global_position
	return Vector3.INF
