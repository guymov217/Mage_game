extends RefCounted
## Resolve the nearest eligible contact once across all owners before
## local metal deflection. Never branch to a second conductor.
static func nearest(manager: Node,at: Vector3,own: Node,seat: int) -> void:
	if not at.is_finite():
		return
	var best := {}
	var gap := Tuning.f("lightning.chain_range_m")
	for cast: Node in manager._alive():
		if cast==own or cast.retired or not cast.has_method(&"live_rod"):
			continue
		for q: Dictionary in cast.changes.values():
			if not cast.live_rod(q,at,seat):
				continue
			var d := at.distance_to(q.at)
			if d<=gap:
				gap = d
				best = {"cast":cast,"q":q}
	if not best.is_empty():
		best.cast.discharge(best.q,at)
