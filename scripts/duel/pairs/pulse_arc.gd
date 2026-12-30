extends RefCounted
## Resolve conductors at the moment of the splash. All links, including
## those via loose metal or a puddle, spend the same hop allowance.
const UP := Vector3.UP
const GroundArc := preload("res://scripts/duel/pairs/ground_arc.gd")
const METALS := ["iron", "steel", "gold", "bronze", "metal"]


static func conductive(c: Node, f: Fighter) -> bool:
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.missing and not part.severed and part.has_meta(&"ord_bone_pin"):
			return true
	if not f.has_meta(&"shiver_ice"):
		for other in c.home._alive():
			if not other.retired and other.has_method(&"iron_wet") and other.iron_wet(f):
				return true
	if is_instance_valid(Matter.current):
		for p: VoxelPart in f.parts:
			if not is_instance_valid(p) or p.missing or p.severed:
				continue
			if p.has_meta(&"ord_rubber_carom"):
				continue
			if float(Matter.current.read(p).wet) > 0.05:
				return true
			for plate: Dictionary in p.get_meta(&"armor", []):
				if plate.mat in METALS and 1 in plate.on:
					return true
	if not f is Creature:
		if ClothLayer.on() and ClothLayer.soak_k(f) > 0.06:
			return true
		for sole: Vector3 in RuneTrap.feet_of(f):
			if c.home.soaked(sole):
				return true
	return false


static func candidates(c: Node, from: Vector3) -> Array:
	var out := []
	for f: Fighter in c.others():
		if not DuelDodge.passing(f) and conductive(c, f):
			out.append({"at": c.skin_at(f, from), "f": f})
	for p: SolidPieces.Piece in c.court.solid.live():
		if p.school == "metal" or p.mat.begins_with("metal"):
			out.append({"at": p.pos, "f": null})
	for trail in c.home._alive():
		if not trail.retired and trail.has_method(&"pyrite_sinks"):
			out.append_array(trail.pyrite_sinks())
		if not trail.retired and trail.has_method(&"iron_knots"):
			for knot: Vector3 in trail.iron_knots():
				out.append({"at":knot,"f":null})
		if not trail.retired and trail.has_method(&"charged_dead"):
			for conductor: Dictionary in trail.charged_dead():
				out.append({"at":conductor.at,"f":null})
		if not trail.retired and trail.has_method(&"nearest_drop"):
			var wet_tip: Vector3 = trail.nearest_drop(from)
			if wet_tip.is_finite():
				out.append({"at":wet_tip, "f":null})
	for pool: Dictionary in c.home.water_floor.pools:
		if float(pool.chill) <= 0.0:
			out.append({"at": pool.at + UP * 0.07, "f": null})
	return out


static func closest(c: Node, points: Array, at: Vector3, reach: float, aim := Vector3.ZERO) -> Dictionary:
	var best := {}
	for point: Dictionary in points:
		var d: Vector3 = point.at - at
		var gap := d.length()
		if gap <= 0.13 or gap >= reach:
			continue
		if not aim.is_zero_approx() and aim.angle_to(d) > deg_to_rad(float(c.cfg.seek_cone_deg)):
			continue
		if c.sees(at, point.at):
			best = point
			reach = gap
	return best


## Change the launch direction only. The real sweep still hits the first
## intervening body, so moving after the wand flashes makes the arc miss.
static func launch(c: Node, from: Vector3, aim: Vector3) -> Vector3:
	var best := closest(c, candidates(c, from), from, float(c.cfg.beam_m), aim)
	if best.is_empty():
		return aim
	c.note("bent", best.at)
	return from.direction_to(best.at)


static func chain(c: Node, start: Vector3, first: Fighter, inlet := {}) -> void:
	var points := candidates(c, start)
	points = points.filter(func(n): return n.f == null or (n.f != first and not c.struck.has(n.f.get_instance_id())))
	var at := start
	for i in int(c.cfg.chain_links):
		var next := closest(c, points, at, float(c.cfg.chain_range_m))
		if i==0 and is_instance_valid(first) and inlet.get("f")==first and is_instance_valid(inlet.get("part")) and c.struck.has(first.get_instance_id()):
			for trail: Node in c.home._alive():
				if not trail.retired and trail.has_method(&"gilt_next"):
					var chosen: Dictionary = trail.gilt_next(c,inlet,points,float(c.cfg.chain_range_m))
					if not chosen.is_empty() and c.sees(at,chosen.at):
						for site: Dictionary in points:
							if site.f==chosen.f:
								site.merge(chosen,true)
								next = site
								break
						break
		if next.is_empty():
			break
		points.erase(next)
		var f: Fighter = next.f
		var d := at.direction_to(next.at)
		var sink := GroundArc.stop(c.court, at, next.at)
		if sink.is_finite():
			c.trace(at, sink)
			break
		c.trace(at, next.at)
		c.note("links", i + 1)
		if f != null:
			if c.warded(f, d, next.at, "lightning"):
				break
			var p: VoxelPart = c.brushes(f, next.at, 0.32)
			if p == null:
				break
			if p.has_meta(&"ord_rubber_carom"):
				c.note("insulated",next.at)
				break
			var weight := float(c.cfg.chain_link_share)
			if next.has("gilt") and is_instance_valid(next.gilt):
				weight *= next.gilt.gilt_gain(c,{"f":f,"part":p,"at":next.at},next)
			c.jolt(f, p, next.at, d, weight, false)
		else:
			c.home.touch("lightning", "burn", next.at, 0.0, at, c, c.source.slot)
		at = next.at
