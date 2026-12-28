extends "res://scripts/duel/pairs/bound_ice.gd"
## A clear cuff has one allegiance and one joint. Armour never changes
## frozen_until. A lock owns only its deadline, and cannot veto damage.
const CUFF := &"force_cuff"
var _offered := {}


func _joint(f: Fighter, p: VoxelPart, at: Vector3) -> VoxelPart:
	if f is Creature:
		return p
	var best: VoxelPart
	var gap := INF
	for side: String in ["L", "R"]:
		for part: String in ["forearm", "upperArm", "thigh", "shin"]:
			var limb: VoxelPart = f.by_name.get(part + side)
			if not _live(limb) or (spec.form == "rune" and part != "shin"):
				continue
			if limb == p:
				return limb
			var point := limb.to_global(limb.to_local(at).clamp(-limb.half_ext, limb.half_ext))
			var dist := at.distance_squared_to(point)
			if dist < gap:
				gap = dist
				best = limb
	return best


func arm() -> void:
	var p := casting_arm()
	if not _live(p) or not lend(source, p, p.global_position):
		coat = 0.0


func lend(f: Fighter, p: VoxelPart, at: Vector3) -> bool:
	var id := f.get_instance_id()
	if not friend(f) or _offered.has(id) or f is Creature:
		return false
	var limb := p if f == source else _joint(f, p, at)
	if not _live(limb) or _hot(limb):
		return false
	_offered[id] = true
	if limb.has_meta(CUFF) and is_instance_valid(limb.get_meta(CUFF)):
		return false
	# At most one protected limb on this person, including their own coat.
	for other: VoxelPart in f.parts:
		if is_instance_valid(other) and other.has_meta(CUFF) and is_instance_valid(other.get_meta(CUFF)):
			return false
	limb.set_meta(CUFF, self)
	var span := coat if f == source else float(cfg.armour_s)
	marks[id] = {"id": id, "f": f, "p": limb, "armour": true, "plain": false, "end": age + span, "bright": age}
	note("armour", limb)
	cue("orb_seat", limb.global_position)
	return true


static func _hot(p: VoxelPart) -> bool:
	return p.spots.any(func(s): return s.kind in ["fire", "sealed_fire"] and float(s.t) > 0.0)


func turns(p: VoxelPart, hardness: float) -> bool:
	if retired or not _live(p) or not is_instance_valid(source) or not source.alive or not is_instance_valid(p.fighter):
		return false
	var m: Dictionary = marks.get(p.fighter.get_instance_id(), {})
	if m.is_empty() or not m.armour or m.p != p or age >= float(m.end) or not friend(m.f) or not m.f.alive:
		return false
	if _hot(p) or hardness > float(cfg.hardness) + 0.0001:
		return false
	if m.plain:
		_end(m, "shattered")
	else:
		_ring(m)
	if p.fighter == source:
		note("shed", p)
	note("turned", p)
	return true


func bind_part(f: Fighter, p: VoxelPart, h: HitEvent, _post: Dictionary) -> void:
	var limb := _joint(f, p, h.point)
	var id := f.get_instance_id()
	if not _live(limb) or _hot(limb) or _offered.has(id):
		return
	_offered[id] = true
	var weight := clampf(float(share.get("ice", 0.0)), 0.0, spec.power * Tuning.f("combo.payload_share"))
	var span := float(cfg.freeze_s) * weight * float(home.room.dazes(f))
	if not controls(f, span):
		note("immune", limb)
		return
	var end := age + span
	# A held beam can close the cuff sooner, never reclaim an expired
	# lock or move its immunity window. Release after a glance gives only
	# a partial lease. Continuous contact earns the full payload share.
	var short := span * 0.56 if spec.form == "beam" else span
	var prior := limb.frozen_until
	var deadline := maxf(prior, VoxelPart.clock() + short)
	limb.frozen_until = deadline
	marks[id] = {"id": id, "f": f, "p": limb, "touch": p, "armour": false, "plain": false,
		"end": age + short, "max_end": end, "prior": prior, "deadline": deadline, "bright": age}
	note("sealed", limb)
	cue("ice_grow", limb.global_position)


func drive(m: Dictionary, p: VoxelPart, dt: float) -> void:
	if m.armour or m.plain or not _live(m.p) or (m.p != p and m.touch != p):
		return
	var until := minf(float(m.max_end), float(m.end) + dt)
	if until <= float(m.end):
		return
	m.end = until
	if is_equal_approx(m.p.frozen_until, float(m.deadline)):
		m.deadline = maxf(float(m.prior), VoxelPart.clock() + until - age)
		m.p.frozen_until = m.deadline
	if not told.has("sustained"):
		note("sustained", m.p)


func _ring(m: Dictionary) -> void:
	if age >= float(m.bright):
		m.bright = age + 0.13
		splash(m.p.global_position, UP, 6, 1.73, 0.036, Art.CLEAR, 0.82, 0.85)
		cue("orb_seat", m.p.global_position)
	note("ring", m.p)


func reaction(m: Dictionary, h: HitEvent, p: VoxelPart) -> void:
	if m.p != p:
		return
	if h.school == "fire" or h.heat > 0.0:
		_end(m, "melted")
	elif h.school == "space":
		_loosen(m)
	elif h.kind == "blunt":
		if m.plain:
			_end(m, "shattered")
		else:
			_ring(m)


func _loosen(m: Dictionary) -> void:
	if m.plain:
		return
	m.plain = true
	splash(m.p.global_position, UP, 7, 1.68, 0.042, Art.CLEAR, 0.42, 0.81)
	note("unbound", m.p)


func release_mark(m: Dictionary) -> void:
	if not is_instance_valid(m.p):
		return
	var limb: VoxelPart = m.p
	if m.armour:
		if limb.has_meta(CUFF) and limb.get_meta(CUFF) == self:
			limb.remove_meta(CUFF)
		if m.f == source:
			coat = 0.0
	elif is_equal_approx(limb.frozen_until, float(m.deadline)):
		limb.frozen_until = float(m.prior) if float(m.prior) > VoxelPart.clock() else 0.0


func _end(m: Dictionary, why: String) -> void:
	marks.erase(m.id)
	release_mark(m)
	if not is_instance_valid(m.p):
		return
	if why in ["shattered", "melted"]:
		splash(m.p.global_position, UP, 11, 2.19, 0.053, Art.COLD, 0.59, 0.75)
		cue("ice_crack" if why == "shattered" else "steam_hiss", m.p.global_position)
	note(why, m.p)


func tend(dt: float) -> void:
	for m: Dictionary in marks.values():
		if not _live(m.p) or not is_instance_valid(m.f) or not m.f.alive or age >= float(m.end):
			_end(m, "released")
		elif _hot(m.p):
			_end(m, "melted")
		elif not m.armour and m.f is Creature:
			if (m.f as Creature).reactor().guarded():
				_end(m, "released")
			else:
				m.f.slow(2.0 * dt, 0.48)
				m.f.stagger = maxf(float(m.f.stagger), dt * 1.56)
		elif not m.armour and not m.plain and m.p.frozen_until < float(m.deadline):
			# An overlapping ordinary rime may have cracked and reset the
			# limb. Keep just our unexpired deadline, no additional lease.
			m.p.frozen_until = m.deadline


func _within(m: Dictionary, at: Vector3, r: float) -> bool:
	if not _live(m.p):
		return false
	var p: VoxelPart = m.p
	return p.to_global(p.to_local(at).clamp(-p.half_ext, p.half_ext)).distance_to(at) <= r + 0.084


func dissolve(at: Vector3, r: float, fire: bool) -> void:
	for m: Dictionary in marks.values():
		if _within(m, at, r):
			if fire:
				_end(m, "melted")
			else:
				_loosen(m)


func shatter(at: Vector3, r: float) -> void:
	super(at, r)
	for m: Dictionary in marks.values():
		if _within(m, at, r):
			if m.plain:
				_end(m, "shattered")
			else:
				_ring(m)
