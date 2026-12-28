extends "res://scripts/duel/pairs/kiln_cast.gd"
## The heavy fragment can weld only at a confirmed stone contact.
## No petrified-body flag is set. A cracked boot remains a real foot.
const SEAM := &"stone_scar"


func gust(at: Vector3, r: float) -> void:
	if not retired:
		deflect(at, r)


func burst() -> void:
	if not source.in_air() and source.state == "stand":
		var p := leg(source)
		if is_instance_valid(p):
			_stamp(source, p, p.to_global(Vector3.DOWN * p.half_ext.y))
	super()


func imbue() -> void:
	super()
	var palm := SleeveHands.hand(source, ev.tip)
	if is_instance_valid(palm):
		_stamp(source, palm, palm.global_position)


# A gauntlet counters at arm's length. Leave room for the weld to
# matter instead of giving a passive riposte a hurled boulder's force.
func _tap(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float) -> bool:
	if spec.form == "imbue":
		k *= float(cfg.gauntlet_k)
	return super(f, p, at, way, k)


func placed(q: Dictionary) -> void:
	q.radius = minf(float(q.r), Tuning.f("alchemy.disc_m") * Tuning.f("combo.payload_share"))
	if spec.form in ["wall", "raise", "beam"]:
		var a: Vector3 = q.at + UP * 0.86
		var ray := PhysicsRayQueryParameters3D.create(a - flat_aim() * 0.83, a + flat_aim() * 1.06, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			var b := SolidPieces.breakable_of(hit.collider)
			if is_instance_valid(b):
				contact_prop(b, hit.position, hit.normal)


func contact_prop(b: Breakable, at: Vector3, n: Vector3) -> void:
	if b.broken or b.has_meta(SEAM) or b.has_meta(&"soft_course") or slabs.size() >= 3:
		return
	var q := {"b":b, "at":at, "n":n, "r":Tuning.f("alchemy.disc_m") * Tuning.f("combo.payload_share"),
		"born":age, "end":age + float(cfg.patch_s), "owner":get_instance_id()}
	q["reply"] = _solid.bind(q)
	b.set_meta(SEAM, q)
	b.hit.connect(q.reply)
	slabs.append(q)
	note("hardened", at)


func _solid(b: Breakable, at: Vector3, j: float, _dir: Vector3, q: Dictionary) -> void:
	if retired or b.broken or at.distance_to(q.at) > float(q.r) or age - float(q.born) < 0.076:
		return
	if j >= float(cfg.crack_J):
		q.end = age
		note("split", at)
	else:
		b.hp = minf(b.hp_max, b.hp + j * j * Breakable.DAMAGE_K * (1.0 - Tuning.f("blades.hard_material_damage")))
		note("hardened_hit", at)


func clear_slab(q: Dictionary) -> void:
	if is_instance_valid(q.b):
		if q.b.has_meta(SEAM) and is_same(q.b.get_meta(SEAM), q):
			q.b.remove_meta(SEAM)
		if q.b.hit.is_connected(q.reply):
			q.b.hit.disconnect(q.reply)
	q.erase("reply")


func _stone(b: Object, a: Vector3) -> bool:
	if not is_instance_valid(b) or not b is StaticBody3D or b.is_queued_for_deletion() or b.has_meta(&"soft_course"):
		return false
	if b.has_meta(SEAM):
		var patch: Dictionary = b.get_meta(SEAM)
		if a.distance_to(patch.at) <= float(patch.r):
			return true
	if b is Breakable:
		return not b.broken and b.kind in ["stone", "slate", "marble"]
	var base := String(b.get_meta(&"surface", b.get_meta(&"material", ""))).to_lower()
	if not base.is_empty():
		return base in ["stone", "slate", "marble"]
	for label: String in ["wood", "carpet", "rug", "ice", "glass"]:
		if label in String(b.name).to_lower() or b.is_in_group(label):
			return false
	return SpellPhysics.surface_of(b) == "stone"


func _contact_at(s: Dictionary) -> Dictionary:
	var p: VoxelPart = s.p
	var foot := p in RuneTrap.shins_of(s.f) or (s.f is Creature and p == Growth.lowest(s.f))
	var at := p.to_global(s.lp)
	if spec.form == "imbue" and not s.self and stains.has(source.get_instance_id()):
		var pair: Dictionary = stains[source.get_instance_id()]
		if _valid_skin(pair):
			var palm: Vector3 = pair.p.to_global(pair.lp)
			if palm.distance_to(at) <= 0.49 and sees(palm, at):
				return {"at":palm, "hand":pair.p, "n":palm.direction_to(at)}
	if foot:
		at = p.to_global(Vector3.DOWN * p.half_ext.y)
	var reach := float(cfg.contact_m)
	var near := {}
	for d: Vector3 in [Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
		var step := reach + (0.064 if foot and d == Vector3.DOWN else 0.0)
		var ray := PhysicsRayQueryParameters3D.create(at - d * 0.058, at + d * step, MASK)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or not _stone(hit.collider, hit.position):
			continue
		var gap := at.distance_to(hit.position)
		if gap < float(near.get("gap", INF)):
			near = {"at":hit.position, "n":hit.normal, "b":hit.collider, "gap":gap}
	return near


func stained(s: Dictionary) -> void:
	s["bond"] = {}
	s["spent"] = false
	s["anchor_origin"] = Vector3.INF
	if s.self and spec.form == "imbue":
		s.spent = true
		return
	_link(s)


func _link(s: Dictionary) -> void:
	var joint := _contact_at(s)
	if joint.is_empty():
		return
	s.spent = true
	var f: Fighter = s.f
	var span := Tuning.f("combo.fossil.fuse_s")
	if s.self:
		if not mobile(f) or not RuneTrap.claim_control(f, span):
			return
	else:
		span = control(f, span)
		if span <= 0.0:
			return
	s.bond = joint
	s.anchor_origin = f.torso.global_position
	s["end"] = age + span
	note("anchored" if s.self else "fused", joint.at)
	cue("rock_knock", joint.at)
	splash(joint.at, joint.n, 9, 1.4, 0.052, Wheel.ROCK, 0.72)


func _parted(s: Dictionary) -> bool:
	var q: Dictionary = s.bond
	if q.has("hand"):
		return not is_instance_valid(q.hand) or q.hand.severed or not q.hand.has_meta(SKIN) or q.hand.get_meta(SKIN) != self
	return not is_instance_valid(q.b) or not _stone(q.b, q.at)


func _free_joint(s: Dictionary) -> void:
	if not s.get("bond", {}).is_empty():
		note("loose", s.id)
		s.bond = {}


func undone(s: Dictionary) -> void:
	_free_joint(s)


func lease_step(s: Dictionary, dt: float) -> void:
	if s.bond.is_empty() and not s.spent:
		_link(s)
	if s.bond.is_empty():
		return
	var f: Fighter = s.f
	if age >= float(s.end) or _parted(s) or not mobile(f) or DuelDodge.passing(f) or flat_gap(f, s.anchor_origin) > 0.86:
		_free_joint(s)
		return
	var goal: Vector3 = ((s.anchor_origin as Vector3) - f.torso.global_position).slide(UP)
	var v := goal.limit_length(0.29) * 4.8
	carry(f, v, 31.0, dt)
	var p: VoxelPart = s.p
	var anchor: Vector3 = s.bond.at
	if s.bond.has("hand"):
		anchor = s.bond.hand.global_position
	var here := p.to_global(s.lp)
	if p in RuneTrap.shins_of(f):
		here = p.to_global(Vector3.DOWN * p.half_ext.y)
	var pull := ((anchor - here) * 26.0 - p.linear_velocity * 3.3).limit_length(16.0)
	p.apply_central_impulse(pull * dt * p.mass)
	if not f is Creature and f.on_ground and f.state == "stand":
		f.reel_v = v
		f.reel_s = dt
		f.reel_t = dt * 1.7


func details(out: Array) -> void:
	for s: Dictionary in stains.values():
		if not is_instance_valid(s.p) or not is_instance_valid(s.f):
			continue
		if s.self and spec.form == "burst":
			for a: Vector3 in RuneTrap.feet_of(s.f):
				for i in 7:
					var d := flat_aim().rotated(UP, i * TAU / 7.0)
					out.append(VoxelShape.cube(a + d * 0.138 + UP * 0.081, 0.112, Wheel.ROCK[i % 3], 0.58))
		if s.bond.is_empty():
			continue
		var a: Vector3 = s.bond.at
		var b: Vector3 = s.p.to_global(s.lp)
		var progress := clampf((age - float(s.born)) * 6.7, 0.0, 1.0)
		for i in 6:
			var side := flat_aim().rotated(UP, TAU * i / 6.0)
			for j in 6:
				var u := j / 6.0
				var p := a.lerp(b, u * progress) + side * (0.105 + 0.21 * (1.0 - u))
				p += UP * (0.067 + u * 0.033 + sin(2.71 * i) * 0.045)
				out.append(VoxelShape.cube(p, 0.115 - 0.042 * u, Wheel.GOLD if j == 3 else Wheel.ROCK[(i+j) % 3], 0.67))
	for q: Dictionary in slabs:
		var side: Vector3 = q.n.cross(UP).normalized() if absf(q.n.y) < 0.86 else Vector3.RIGHT
		var along: Vector3 = q.n.cross(side)
		for i in range(-4,5):
			for j in range(-4,5):
				if i*i+j*j < 18:
					var p: Vector3 = q.at + side*i*0.17 + along*j*0.18 + q.n*0.061
					out.append(VoxelShape.cube(p, 0.183, Wheel.ROCK[absi(i*2+j)%4], 0.45))
