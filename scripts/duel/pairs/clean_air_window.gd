extends RefCounted
## Work on the actual volumes. The room still owns their evolution and
## expiry. Displaced steam retains its previous height and curls around
## the window's lip. A solid wall prevents moving vapour across it.
const Steam := preload("res://scripts/duel/pairs/steam.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")
const UP := Vector3.UP


static func _edge(c: Node, p: Vector3, at: Vector3, reach: float, i: int) -> Vector3:
	var d := p - at
	if d.length_squared() >= reach * reach or not c.sees(at, p):
		return Vector3.INF
	var across := d.slide(UP).normalized()
	if across.is_zero_approx():
		across = c.flat_aim().cross(UP) * (-1.0 if i % 2 else 1.0)
	# A small forward-biased curl prevents two neighbouring windows
	# from passing the same parcel back and forth indefinitely.
	var edge := sqrt(maxf(0.0, reach * reach - d.y * d.y)) + 0.035
	for angle: float in [0.0, 0.72, -0.72, 1.57, -1.57]:
		var next := at + UP * d.y + across.rotated(UP, angle) * edge
		if c.sees(p, next):
			return next
	return p


static func _steam(c: Node, cloud: Steam, at: Vector3, radius: float) -> int:
	var n := 0
	for p: Dictionary in cloud.parcels:
		var next := _edge(c, p.at, at, radius + float(p.r), int(p.n))
		if not next.is_finite():
			continue
		n += 1
		if next.is_equal_approx(p.at):
			p.t = p.life
			continue
		p.at = next
		var d := (next - at).slide(UP).normalized()
		p.vel = UP * float(p.vel.y) + d * 0.35 + d.cross(UP) * (1.38 if int(p.n) % 2 else -1.38)
	return n


static func _matter(c: Node, at: Vector3, radius: float) -> int:
	var n := 0
	for v: Dictionary in c.court.matter.clouds:
		var next := _edge(c, v.centre, at, radius + float(v.radius), int(v.get("id", 0)))
		if not next.is_finite():
			continue
		n += 1
		if next.is_equal_approx(v.centre):
			v.t = v.life
			v.density = 0.0
		else:
			if v.has("origin"):
				v.origin += next - (v.centre as Vector3)
			v.centre = next
	if is_instance_valid(c.home.scar):
		for p: Dictionary in c.home.scar.plumes:
			var origin: Vector3 = p.at
			var mid := origin + UP * clampf(at.y - origin.y, 0.0, 1.92)
			var next := _edge(c, mid, at, radius + float(p.r), int(p.seed))
			if next.is_finite() and not next.is_equal_approx(mid):
				p.at = origin + next - mid
				n += 1
	return n


static func _mixed(c: Node, at: Vector3, radius: float) -> int:
	var spells := c.court.get_node_or_null("DuelSpells") as Node
	if not is_instance_valid(spells):
		return 0
	var n := 0
	for child in spells.get_children():
		if not child is Mix or child.is_queued_for_deletion() or child.kind not in ["steam_cloud", "steam_lane", "grit", "blizzard"]:
			continue
		for v: Dictionary in child.active:
			if float(v["until"]) <= child.age or v.shape not in ["cloud", "corridor", "vortex"]:
				continue
			var rise := UP * Mix.Look.steam_lift(child.age - float(v.born), child.cfg) if child.kind in ["steam_cloud", "steam_lane"] else Vector3.ZERO
			var near: Vector3 = v.at + rise
			if v.shape == "corridor" and not (v.to as Vector3).is_equal_approx(v.at):
				near = Geometry3D.get_closest_point_to_segment(at, near, v.to + rise)
			if near.distance_to(at) < radius + float(v.radius) and c.sees(at, near):
				# Legacy fields are indivisible. Their native counter
				# also expires the volume rather than moving its damage.
				v["until"] = child.age
				n += 1
	return n


static func clear(c: Node, at: Vector3, radius: float, slot := -1) -> int:
	var n := _matter(c, at, radius) + _mixed(c, at, radius)
	for other in c.home._alive():
		if other.has_method(&"clear_air_window"):
			if other.clear_air_window(str(c.cast_id) + "/" + str(slot), at, radius, 1.35 * float(c.cfg.haze_s)):
				n += 1
		for child in other.get_children():
			if child is Steam:
				n += _steam(c, child, at, radius)
	return n
