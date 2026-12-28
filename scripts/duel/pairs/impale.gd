extends "res://scripts/duel/pairs/bound_ice.gd"
## The arrow needs a real backing on its continuation. A short lease
## holds the person upright. A deliberate pull widens ONE original cut.
var _return := {}
var _tried := {}


func retort(h: HitEvent, p: VoxelPart) -> void:
	# An actual monster bite can catch in the coat. A distant wizard's
	# Bolt only knocks off a few crystals. The grip check runs separately.
	if h.has_meta(&"attacking_creature") and _return.is_empty():
		_return = coat_hit(h, p.global_position)
		coat = 0.0


func waiting() -> bool:
	return not retired and not _return.is_empty()


func _clasp() -> void:
	if coat > 0.0 and source.grabbed_by is Fighter and is_instance_valid(source.grabbed_by):
		var hand: Fighter = source.grabbed_by
		if _allowed(hand):
			_return = coat_grab(hand, source.torso.global_position)
	if _return.is_empty():
		return
	var answer := _return
	_return = {}
	for f: Fighter in others():
		if not coat_from(f, answer) or not _allowed(f):
			continue
		var p := brushes(f, answer.at, float(cfg.coat_m)) if f is Creature else Palm.hand(f, answer.at)
		if not f is Creature:
			if source.grabbed_by != f or not f.holding is Dictionary or not f.arm.has(f.holding.get("side", "")):
				return
			p = f.arm[f.holding.side].fore
		if not _live(p):
			return
		var at := p.to_global(p.to_local(answer.at).clamp(-p.half_ext, p.half_ext))
		if at.distance_to(answer.at) > float(cfg.coat_m) or not sees(at, answer.at):
			return
		coat = 0.0
		if _touch(f, p, at, at - (answer.at as Vector3), 0.78):
			note("caught", p)
		return


func _backing(h: HitEvent, post: Dictionary) -> Dictionary:
	if spec.form == "imbue":
		if source.torso.global_position.distance_to(h.point) > float(cfg.coat_m):
			return {}
		return {"base": source.torso, "local": source.torso.to_local(h.point).clamp(-source.torso.half_ext, source.torso.half_ext)}
	if not post.is_empty():
		if not posts.has(post):
			return {}
		var axis := Basis.looking_at(flat_aim(), UP)
		var local := (axis.inverse() * (h.point - (post.at as Vector3))).clamp(
			Vector3(-float(cfg.post_w)*0.5, 0.19, -0.2), Vector3(float(cfg.post_w)*0.5, float(cfg.post_h), 0.2))
		var anchor: Vector3 = post.at + axis * local
		if h.point.distance_to(anchor) > Tuning.f("combo.impale.reach_m"):
			return {}
		return {"post": post, "anchor": anchor}
	var line := Vector3.DOWN if spec.form == "rune" else -h.normal
	var ray := PhysicsRayQueryParameters3D.create(h.point, h.point + line * Tuning.f("combo.impale.reach_m"), MASK)
	var q := get_world_3d().direct_space_state.intersect_ray(ray)
	if q.is_empty() or not q.collider is StaticBody3D:
		return {}
	return {"base": q.collider, "local": q.collider.to_local(q.position)}


func _back(link: Dictionary) -> Vector3:
	if link.has("post"):
		return link.anchor if posts.has(link.post) else Vector3.INF
	if not is_instance_valid(link.base) or link.base.is_queued_for_deletion() or link.base.collision_layer == 0:
		return Vector3.INF
	if link.base is Breakable and link.base.broken:
		return Vector3.INF
	return link.base.to_global(link.local)


func bind_part(f: Fighter, p: VoxelPart, h: HitEvent, post: Dictionary) -> void:
	if not f is Creature and p == f.head:
		return
	var link := _backing(h, post)
	if link.is_empty():
		note("open_stab", p)
		return
	var anchor := _back(link)
	if not anchor.is_finite():
		return
	var id := f.get_instance_id()
	if not marks.has(id):
		if _tried.has(id):
			return
		_tried[id] = true
		var span := Tuning.f("combo.impale.hold_s") * float(home.room.dazes(f))
		if not controls(f, span):
			note("immune", p)
			return
		marks[id] = {"id": id, "f": f, "end": age + span, "tension": 0.0, "drive": 0.0, "links": []}
	var m: Dictionary = marks[id]
	if not m.links.is_empty() and (m.links.size() >= 3 or link.get("base") != m.links[0].get("base")):
		return
	var local := p.to_local(h.point).clamp(-p.half_ext, p.half_ext)
	link.merge({"p": p, "entry": local, "at": p.to_global(local), "anchor": anchor,
		"dir": -h.normal, "offset": p.to_global(local) - anchor})
	m.links.append(link)
	note("pinned", p)
	note("nails", m.links.size())
	cue("impact_stone", anchor)


func _bite(m: Dictionary, link: Dictionary, tearing: bool) -> void:
	var p: VoxelPart = link.p
	if not _live(p) or not home.can_hit(m.f):
		return
	var k := float(cfg.tear_k if tearing else cfg.drive_k)
	# The new plug overlaps the moving wound. Offset it one thin edge
	# so the second bite removes flesh even if its centre is already air.
	var axis: Vector3 = link.dir
	var tangent := axis.cross(UP).normalized()
	if tangent.is_zero_approx():
		tangent = Vector3.RIGHT
	var at := p.to_global(link.entry) + tangent * (0.034 if tearing else -0.019)
	var h := blow(m.f, p, at, axis, budget * k, "ice", "stab")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"depth_k", 0.68)
		h.set_meta(&"wsz", 0.52)
		eats(h, float(cfg.gouge_m) * 0.86)
		note("torn" if tearing else "deeper", p)
		cue("ice_crack" if tearing else "impact_stone", at)


func drive(m: Dictionary, p: VoxelPart, dt: float) -> void:
	if m.drive < 0.0 or m.links.is_empty() or m.links[0].p != p:
		return
	m.drive += dt
	if m.drive >= float(cfg.drive_s):
		m.drive = -1.0
		_bite(m, m.links[0], false)


func _step_pin(m: Dictionary, dt: float) -> bool:
	var f: Fighter = m.f
	if not home.can_hit(f) or age >= float(m.end) or (not f is Creature and f.state != "stand"):
		return false
	if f is Creature and (f as Creature).reactor().guarded():
		return false
	for link: Dictionary in m.links.duplicate():
		var anchor := _back(link)
		if not anchor.is_finite() or not _live(link.p):
			m.links.erase(link)
			continue
		link.at = link.p.to_global(link.entry)
		link.anchor = anchor
		if (link.at as Vector3).distance_to(anchor) > Tuning.f("combo.impale.reach_m") + 0.61:
			m.links.erase(link)
	if m.links.is_empty():
		return false
	var first: Dictionary = m.links[0]
	var away := (f.torso.global_position - (first.anchor as Vector3)).slide(UP)
	var pull := f.last_move.slide(UP)
	var trying := not f is Creature and pull.length() > 0.25 and (away.length() < 0.23 or pull.normalized().dot(away.normalized()) > 0.12)
	m.tension = float(m.tension) + dt if trying else maxf(0.0, float(m.tension) - dt * 2.0)
	if DuelDodge.passing(f) or m.tension >= float(cfg.tear_s):
		_bite(m, first, true)
		return false
	f.slow(2.0 * dt, 0.06)
	for link: Dictionary in m.links:
		var p: VoxelPart = link.p
		var error: Vector3 = link.anchor + link.offset - link.at
		if not p.freeze and error.length() > 0.071:
			var correction := error.slide(UP).limit_length(0.4) * 2.5
			p.apply_central_impulse(correction * p.mass * dt * float(cfg.pull_mps2) * float(home.room.yields(f)) / m.links.size())
	return true


func tend(dt: float) -> void:
	_clasp()
	for m: Dictionary in marks.values():
		if not _step_pin(m, dt):
			marks.erase(m.id)
			note("released")


func dissolve(at: Vector3, r: float, fire: bool) -> void:
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("melted" if fire else "unbound", at)
	for m: Dictionary in marks.values():
		for link: Dictionary in m.links.duplicate():
			var near_point := Geometry3D.get_closest_point_to_segment(at, link.at, link.anchor)
			if at.distance_to(near_point) <= r + 0.11:
				m.links.erase(link)
				splash(near_point, UP, 7, 1.91, 0.055, Art.COLD, 0.36, 0.92)
				note("melted" if fire else "unbound", link.p)
				cue("steam_hiss" if fire else "ice_crack", near_point)
		if m.links.is_empty():
			marks.erase(m.id)
