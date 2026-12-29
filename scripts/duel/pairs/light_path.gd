extends RefCounted
## Only a caller tracing an optical ray opts in. A solid spell or sound
## wave continues on its own path. Cover on the first leg wins.
const UP := Vector3.UP


static func segment(a: Vector3, b: Vector3, caster: Fighter) -> Dictionary:
	if a.distance_squared_to(b) < 0.000001:
		return {}
	var hit := SpellPhysics.beam_contact(a, b, caster)
	return hit if not hit.is_empty() and a.distance_to(hit.at) <= a.distance_to(b) + 0.002 else {}


static func trace(c: Node, a: Vector3, b: Vector3, skip_owner := true) -> Dictionary:
	var caster: Fighter = c.source if skip_owner else null
	var hit := segment(a, b, caster)
	var end: Vector3 = hit.get("at", b)
	var dir := a.direction_to(b)
	var m := crossing(c, a, end, dir)
	var turn: Vector3 = m.turn
	var lens := preload("res://scripts/duel/pairs/lens_sink.gd").nearest(c,a,turn if turn.is_finite() else end)
	if not lens.is_empty():
		return preload("res://scripts/duel/pairs/lens_sink.gd").terminate(c,lens)
	if turn.is_finite():
		var best := a.distance_to(turn)
		dir = m.dir
		var bent := turn + dir * maxf(0.0, a.distance_to(b) - best)
		hit = segment(turn, bent, caster)
		end = hit.get("at", bent)
		lens = preload("res://scripts/duel/pairs/lens_sink.gd").nearest(c,turn,end)
		if not lens.is_empty():
			# The mirage already used the visible first turn. Stop on the
			# second leg and let the well draw the remaining short curve.
			lens.cast.consume_path(c,lens)
			return {"hit":{},"to":lens.turn,"turn":turn,"dir":dir,"eaten":true}
		if not hit.is_empty():
			hit.mirage = turn
			hit.bent_to = end
	return {"hit":hit, "to":end, "turn":turn, "dir":dir}


static func contact(c: Node, a: Vector3, b: Vector3, skip_owner := true) -> Dictionary:
	return trace(c, a, b, skip_owner).hit


static func crossing(c: Node, a: Vector3, end: Vector3, direction: Vector3) -> Dictionary:
	if not c.is_inside_tree():
		return {"turn":Vector3.INF,"dir":direction}
	var dir := direction
	var turn := Vector3.INF
	var lift := 0.0
	var best := a.distance_to(end)
	for field: Node in c.get_tree().get_nodes_in_group(&"pair_mirage"):
		if field.court != c.court or field.retired or field.is_queued_for_deletion():
			continue
		var p: Vector3 = field.intersection(a, end)
		if p.is_finite() and a.distance_to(p) + 0.002 < best:
			best = a.distance_to(p)
			turn = p
			lift = deg_to_rad(float(field.lift_deg))
	if turn.is_finite() and not dir.slide(UP).is_zero_approx():
		var horizontal := dir.slide(UP).normalized()
		var angle := minf(PI * 0.489, asin(clampf(dir.y, -1.0, 1.0)) + lift)
		dir = horizontal * cos(angle) + UP * sin(angle)
	return {"turn":turn, "dir":dir}
