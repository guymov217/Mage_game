extends Node
## SolidPieces uses sweeps, so even a fast bolt can swat a tiny
## moving coin. Its shot continues on the original course.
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
	if cast.retired or not cast.home.live() or p.ward_hit or p.state != SolidPieces.FLY:
		return {}
	if p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == cast:
		return {}
	var best := {}
	for q: Dictionary in cast.coins:
		if not q.live or not is_instance_valid(q.body):
			continue
		var at: Vector3 = q.body.global_position
		var u := Sweep.entry(p.pos, p.pos + motion, at, float(cast.cfg.coin_r_m) + p.radius)
		if not is_finite(u) or u >= float(best.get("fraction", INF)):
			continue
		var point := p.pos.lerp(p.pos + motion, u)
		if cast.sees(point, at):
			best = {"curtain":self, "fraction":u, "at":point, "coin":q}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if not cast.retired and p.state == SolidPieces.FLY and cut.coin.live:
		cast.loose(cut.coin, "swat")
	# A coin is a breakable target, never a free second Ward.
	return false
