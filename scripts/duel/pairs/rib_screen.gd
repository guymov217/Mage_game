extends "res://scripts/duel/pairs/iron_intercept.gd"
## Only a plate that has arrived can stop a swept incoming piece.
## Life and current reach the ribs, regardless of the plating.
func cross_piece(p: SolidPieces.Piece,motion: Vector3) -> Dictionary:
	if cast.retired or p.state!=SolidPieces.FLY or p.ward_hit or p.caster==cast.source or p.school in ["lightning","life"] or p.kind not in ["cut","blunt","stab"]:
		return {}
	var best := {}
	for s: Dictionary in cast.racks:
		if is_instance_valid(s.guard):
			continue
		for e: Dictionary in s.items:
			if not e.ready or not is_instance_valid(e.b) or e.b is Weapon:
				continue
			var pt: Vector3 = e.b.global_position
			var u := Sweep.entry(p.pos,p.pos+motion,pt,0.144+p.radius)
			if is_finite(u) and u<float(best.get("fraction",INF)) and cast.sees(p.pos+motion*u,pt):
				best = {"curtain":self,"fraction":u,"at":p.pos+motion*u,"rack":s,"piece":e}
	return best


func intercept(p: SolidPieces.Piece,cut: Dictionary) -> bool:
	if cast.retired or p.state!=SolidPieces.FLY or cut.piece not in cut.rack.items:
		return false
	cast.lose_plate(cut.rack,cut.piece)
	p.pos = cut.at
	p.state = SolidPieces.GONE
	cast.note("defended",p.id)
	cast.cue("brand_clang",cut.at)
	return true
