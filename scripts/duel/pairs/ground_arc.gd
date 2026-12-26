extends Node
## One interception surface per live cast in this court. Ordinary Bolts
## use the existing swept-body test. Optical arcs and individual links
## ask stop() before spending a Ward or inflicting a hit.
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
	return {}  # A physical throw is not a blade curtain.


## First entry into a sphere, not the point of closest approach. A ray
## that starts inside it is grounded immediately.
static func entry(a: Vector3, b: Vector3, tip: Vector3, radius: float) -> float:
	var v := b - a
	var start := a - tip
	var d := start.length_squared() - radius * radius
	if d <= 0.0:
		return 0.0
	var span := v.length_squared()
	var along := -v.dot(start)
	var disc := along * along - span * d
	if span < 0.0000001 or along < 0.0 or disc < 0.0:
		return INF
	var u := (along - sqrt(disc)) / span
	return u if u >= 0.0 and u <= 1.0 else INF


func grounding(a: Vector3, b: Vector3, p: SolidPieces.Piece = null) -> Dictionary:
	if cast.retired or cast.is_queued_for_deletion():
		return {}
	var best := {}
	var arc := p == null or p.school == "lightning"
	for e: Dictionary in cast.electrodes():
		var tip: Vector3 = e.at
		if not arc and e.has("foot") and tip.distance_squared_to(e.foot) > 0.001:
			# A blunt shot may clip the shaft as well as the crown.
			tip = Geometry3D.get_closest_points_between_segments(a, b, e.foot, tip)[1]
		var radius := float(e.r) if arc else float(e.body_m) + p.radius
		if radius <= 0.0 or (arc and float(e.r) <= 0.0):
			continue
		var u := entry(a, b, tip, radius)
		if not is_finite(u) or u >= float(best.get("fraction", INF)):
			continue
		var at := a.lerp(b, u)
		if cast.sees(at, tip):
			best = {"curtain": self, "fraction": u, "at": at, "e": e, "a": a}
	return best


## Returns the actual sink for the caller's arc drawing. Only the first
## sink in the clipped segment is told and no damage is propagated.
static func stop(court: Courtyard, a: Vector3, b: Vector3) -> Vector3:
	if not is_instance_valid(court) or not is_instance_valid(court.solid) or not a.is_finite() or not b.is_finite():
		return Vector3.INF
	var best := {}
	for gate: Node in court.solid.blade_walls:
		if not is_instance_valid(gate) or not gate.has_method(&"grounding"):
			continue
		var candidate: Dictionary = gate.grounding(a, b)
		if not candidate.is_empty() and float(candidate.fraction) < float(best.get("fraction", INF)):
			best = candidate
	if best.is_empty():
		return Vector3.INF
	best.curtain.cast.ground_link(best.e, a, best.at)
	return best.e.at


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if (p.has_meta(&"unique_pair") and p.get_meta(&"unique_pair") == cast) or p.ward_hit or p.state != SolidPieces.FLY:
		return {}
	if p.school != "lightning" and not cast.strikes_stone(p):
		return {}
	return grounding(p.pos, p.pos + motion, p)


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if cast.retired or p.state != SolidPieces.FLY:
		return false
	if p.school != "lightning":
		return cast.struck_stone(p, cut)
	cast.ground_link(cut.e, cut.a, cut.at)
	p.pos = cut.e.at
	p.state = SolidPieces.GONE
	p.outcome = "grounded"
	return true
