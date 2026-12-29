extends RefCounted
## Query only the unobstructed part of an optical path. A preview cannot
## spend an earlier occluder or consume the next flash of a cast.
const WELLS := &"ord_dark_wells"


static func nearest(c: Node,a: Vector3,b: Vector3,flash := false) -> Dictionary:
	if not c.is_inside_tree() or not c.get_tree().has_group(WELLS):
		return {}
	var best := INF
	var answer := {}
	for lens: Node in c.get_tree().get_nodes_in_group(WELLS):
		if c==lens or lens.court!=c.court or lens.retired or lens.is_queued_for_deletion():
			continue
		var q: Dictionary = lens.find_path(c,a,b,flash)
		if not q.is_empty() and a.distance_squared_to(q.turn)<best:
			best = a.distance_squared_to(q.turn)
			answer = q
	return answer


static func terminate(c: Node,lens: Dictionary) -> Dictionary:
	lens.cast.consume_path(c,lens)
	var d: Vector3 = lens.turn.direction_to(lens.core)
	if d.is_zero_approx():
		d = lens.axis
	return {"hit":{},"turn":lens.turn,"to":lens.core,"dir":d,"eaten":true}
