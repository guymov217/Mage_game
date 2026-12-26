extends RefCounted
## An iron target is not necessarily a magnet. A passive railing can
## pull the gritted limb, but cannot turn an incoming Razor by itself.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Growth := preload("res://scripts/duel/pairs/growth.gd")


static func active(c: Node) -> Array:
	var sites := []
	for other: Node in c.home._alive():
		if other == c or other.retired or other.source == c.source or not other.has_method(&"iron_sites"):
			continue
		other.iron_sites(sites, c.source)
	return sites.filter(func(q): return q.get("magnet", false) and q.get("caster") != c.source)


## The School Lab double-Metal field has a short windup and a shared
## loose-conductor cap. Intercepts leave a dead chip, never a new shot.
static func field(c: Node, p: SolidPieces.Piece, sites: Array, dt: float) -> bool:
	if p.has_meta(&"lightning_bent"):
		return false
	var tuning: Dictionary = Tuning.value("lab.iron_edge")
	var lab: Node = c.home.lab()
	if is_instance_valid(lab) and is_instance_valid(lab.forces):
		for row: Dictionary in lab.forces.fields:
			if row.id != "metal" or row.owner == c.source or not is_instance_valid(row.target):
				continue
			var t := float(c.duel.clock) - float(row.begin)
			if t < 0.12 or t > 1.14 or row.props.size() + int(row.get("caught_iron", 0)) >= int(lab.cfg.max_props):
				continue
			var at: Vector3 = row.target.torso.global_position if row.follow else row.at
			if row.follow and (at.distance_to(row.at) > float(lab.cfg.radius_m) or not c.sees(at, row.at)):
				continue
			if p.pos.distance_to(at) <= float(lab.cfg.radius_m) and c.sees(at, p.pos):
				row.caught_iron = int(row.get("caught_iron", 0)) + 1
				c.caught_magnet(p, at)
				return true
	var closest := float(tuning.field_m)
	var aim := Vector3.INF
	for q: Dictionary in sites:
		var at: Vector3 = q.at
		var gap := at.distance_to(p.pos)
		if gap < closest and c.sees(p.pos, at):
			aim = at
			closest = gap
	if not aim.is_finite():
		return false
	if closest <= float(tuning.catch_m) + p.radius:
		c.caught_magnet(p, aim)
		return true
	var axis := p.vel.cross(aim - p.pos)
	if not axis.is_zero_approx():
		var rad := minf(p.vel.angle_to(aim - p.pos), deg_to_rad(float(tuning.field_deg_s)) * dt)
		p.vel = p.vel.rotated(axis.normalized(), rad)
		if not c.told.has("steered"):
			c.note("steered", p.pos)
	return true


## Nearest exposed iron face in reach. Resolve the surface before the
## range comparison, because a wide grate can have a distant origin.
static func attractor(c: Node, f: Fighter, at: Vector3) -> Vector3:
	var sites := Iron.targets(c, f)
	for site: Dictionary in sites:
		if site.has("prop"):
			var box: AABB = Growth.box_of(site.prop)
			var face := at.clamp(box.position, box.end)
			site.at = face.lerp(box.get_center(), 0.03)
		elif site.has("piece"):
			# Grit does not follow a departing missile beyond the reach.
			site.at = site.piece.pos
	var reach := minf(Tuning.f("metal.home_range"), Tuning.f("combo.disarm_max_m"))
	return Iron.nearest(c, at, sites, reach)
