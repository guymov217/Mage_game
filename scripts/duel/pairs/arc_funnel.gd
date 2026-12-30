extends "res://scripts/duel/pairs/ground_arc.gd"
## Keep the actor's own RID out of its sight test. Other colliders
## still forbid the pickup. Shared GroundArc.stop chooses the first sink.
func grounding(a: Vector3,b: Vector3,p: SolidPieces.Piece = null) -> Dictionary:
	if not is_instance_valid(cast) or cast.retired or (p!=null and p.school!="lightning"):
		return {}
	var best := {}
	for e: Dictionary in cast.electrodes():
		var u := entry(a,b,e.at,float(e.r))
		if not is_finite(u) or u>=float(best.get("fraction",2.0)):
			continue
		var at := a.lerp(b,u)
		if e.body._clear(at):
			best = {"curtain":self,"fraction":u,"at":at,"e":e,"a":a}
	return best


func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if p.school!="lightning" or p.has_meta(&"catcher_hold"):
		return {}
	return super(p,motion)


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if not is_instance_valid(cast) or cast.retired or cut.get("curtain")!=self or p.school!="lightning" or (p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair")==cast) or p.has_meta(&"catcher_hold") or p.ward_hit:
		return false
	var e: Dictionary = cut.e
	if not is_instance_valid(e.body) or e.body.dead or e.body.is_queued_for_deletion() or e.body not in cast.walkers:
		return false
	if not is_instance_valid(e.body.pilot) or not e.body.pilot.alive or e.body.global_position.distance_to(cut.at)>float(e.r)+0.001 or not e.body._clear(cut.at):
		return false
	e.at = e.body.global_position
	return super(p,cut)
