extends Node
## Both orders share swept, two-sided interception. The droplets or
## globes are real hit volumes. A shot through a gap costs nothing.
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
var cast: Node
var solid: SolidPieces


func bind(c: Node) -> void:
	cast = c
	solid = c.court.solid
	c.add_child(self)
	solid.blade_walls.append(self)


func _exit_tree() -> void:
	if is_instance_valid(solid):
		solid.blade_walls.erase(self)


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if cast.retired or cast.is_queued_for_deletion() or p.ward_hit or p.contacts > 0 or p.state != SolidPieces.FLY:
		return {}
	if p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == cast:
		return {}
	var best := {}
	var end := p.pos + motion
	for b: Dictionary in cast.beads:
		if not cast.accepts(b, p):
			continue
		var r := float(b.r) + p.radius
		var u := Sweep.entry(p.pos, end, b.at, r)
		if not is_finite(u) or u >= float(best.get("fraction", INF)):
			continue
		var at := p.pos.lerp(end, u)
		if cast.sees(at, b.at):
			best = {"curtain": self, "fraction": u, "at": at, "bead": b}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if cast.retired or p.state != SolidPieces.FLY or not cast.accepts(cut.bead, p):
		return false
	return cast.catch_piece(cut.bead, p, cut.at)
