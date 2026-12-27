extends Node
## A swept contact with one row of upright ash columns. The wand dust
## transmits along the shot, while the night gate eats its first shot.
const Sweep := preload("res://scripts/duel/pairs/ground_arc.gd")
const UP := Vector3.UP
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
	if cast.retired or not cast.home.live() or p.ward_hit or p.state != SolidPieces.FLY or cast.posts.is_empty():
		return {}
	if p.get_meta(&"dust_gate_id", -1) == cast.cast_id or p.caster == cast.source or not is_instance_valid(p.caster):
		return {}
	if not p.caster is Creature and cast.friend(p.caster):
		return {}
	var best := {}
	var radius := float(cast.cfg.wall_half_m) / (int(cast.cfg.wall_n) - 1) + 0.043
	var height := float(cast.cfg.gate_h)
	for foot: Vector3 in cast.posts:
		var axis := Geometry3D.get_closest_points_between_segments(p.pos, p.pos + motion, foot + UP * radius, foot + UP * (height - radius))
		var u := Sweep.entry(p.pos, p.pos + motion, axis[1], radius + p.radius)
		if not is_finite(u) or u >= float(best.get("fraction", INF)):
			continue
		var at := p.pos + motion * u
		if cast.sees(p.pos, at) and cast.sees(axis[1], at):
			best = {"curtain":self, "fraction":u, "at":at}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if cast.retired or cast.posts.is_empty() or p.state != SolidPieces.FLY:
		return false
	p.set_meta(&"dust_gate_id", cast.cast_id)
	return cast.crossed(p, cut.at)
