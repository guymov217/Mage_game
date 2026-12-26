extends Node
## Swept contact with the visible iron. The orbiting coat only bends
## moving metal. The loose hand can instead be struck out of the air.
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
	if cast.retired or not cast.home.live() or p.ward_hit or p.state != SolidPieces.FLY or p.get_meta(&"leash_skip", -1) == cast.cast_id:
		return {}
	if p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == cast:
		return {}
	var iron := p.school == "metal" or p.has_meta(&"iron_edge")
	var best := {}
	var end := p.pos + motion
	for magnet: Dictionary in cast.magnets():
		if magnet.guard:
			if not iron or p.caster == cast.source or p.vel.dot(magnet.at - p.pos) < 0.0:
				continue
		elif not iron and p.kind != "blunt" and p.school not in ["arcane", "lightning"]:
			continue
		var u := Sweep.entry(p.pos, end, magnet.at, float(magnet.r) + p.radius)
		if not is_finite(u) or u >= float(best.get("fraction", INF)):
			continue
		var point := p.pos.lerp(end, u)
		if cast.sees(point, magnet.at):
			best = {"curtain":self, "fraction":u, "at":point, "row":magnet, "iron":iron}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if cast.retired or p.state != SolidPieces.FLY:
		return false
	p.set_meta(&"leash_skip", cast.cast_id)
	if cut.row.guard:
		if cast.coat <= 0.0 or not is_instance_valid(cast.source):
			return false
		var axis := p.vel.cross(Vector3.UP)
		if axis.is_zero_approx():
			axis = Vector3.RIGHT
		var aim: Vector3 = cut.at - cast.source.torso.global_position
		var turn := 1.0 if aim.dot(axis) < 0.0 else -1.0
		p.pos = cut.at
		p.vel = p.vel.rotated(Vector3.UP, turn * deg_to_rad(float(cast.cfg.coat_bend_deg)))
		p.set_meta(&"lightning_bent", true)
		cast.coat = 0.0
		cast.note("turned", p.id)
		cast.cue("brand_clang", cut.at)
		return true
	var q: Dictionary = cut.row.q
	if q.is_empty() or not q.get("live", true):
		return false
	if cut.iron and p.has_meta(&"unique_pair"):
		var other: Variant = p.get_meta(&"unique_pair")
		if is_instance_valid(other) and other.has_method(&"caught_magnet"):
			other.caught_magnet(p, cut.at)
			cast.note("caught_iron", cut.at)
			cast.drop(q, "knocked")
			return true
	cast.drop(q, "knocked")
	return false
