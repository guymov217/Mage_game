extends "res://scripts/duel/pairs/frost_mouth.gd"
const Seam := preload("res://scripts/duel/pairs/frost_seam.gd")
var locks := {}
var _split := 0.0


func start() -> void:
	court.hits.landed.connect(_later_blow)
	super()


func _later_blow(h: HitEvent, f: Fighter, part: VoxelPart, report: Dictionary) -> void:
	if retired or not is_instance_valid(f) or f is Creature or not eligible(f) or not locks.has(f.get_instance_id()):
		return
	var id := f.get_instance_id()
	var s: Dictionary = locks[id]
	if not is_instance_valid(part) or part.severed or part.missing or part.freeze or part.prosthetic != "" or part not in s.parts:
		return
	if part.frozen_until != float(s.until) or part.frozen_until <= VoxelPart.clock() or part not in RuneTrap.shins_of(f):
		return
	if report.is_empty() or report.get("blocked", false) or report.get("stopped", false) or report.get("clot", false) or report.get("cocoon", false):
		return
	var limits: Dictionary = Tuning.value("lab.frostbite")
	if age - float(s.born) < float(limits.show_s) or not Seam.breaks(h, false, false, limits):
		return
	# The later blunt spell owns the shatter and its one-part ledger.
	# A paired knee remains attached, and both locks end here.
	var at := part.global_position
	_release_knee(id, "snapped")
	h.set_meta(&"severed_part", part.part_name)
	if h.has_meta(&"cast"):
		SpellHits.spell_state(h)["severed_part"] = part.part_name
	var pieces := report if report.has("severed") else {"severed":[], "removed":[]}
	f.detach_limb(part, pieces, true)
	SpellHits.send_off(part, {"dir":h.velocity.normalized(), "axis":SpellHits.edge_line(h, -h.normal)})
	cue("ice_crack", at)
	splash(at, UP, 18, 2.18, 0.065, Frost.COLD, 0.97)


func exit_vector(at: Vector3) -> Vector3:
	if spec.form in ["rune", "raise"]:
		return UP * float(cfg.drop_m)
	var d := flat_aim()
	if spec.form == "nova":
		d = (at - feet_point()).slide(UP).normalized()
	var side := d.rotated(UP, _split) * float(cfg.offset_m)
	return side + UP * (0.364 + _tile_rise(at + side))


# The mark can hit bedrock between flagstones while the low aperture spans
# a tile. Seat it on the tile once, before the warning. Never climb cover.
# Both of the normal stand, sphere and sight checks still use this one exit.
func _tile_rise(base: Vector3) -> float:
	var rise := 0.0
	var world := get_world_3d().direct_space_state
	for d: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var sample := base + d * 0.13
		var query := PhysicsRayQueryParameters3D.create(sample + UP * 0.30, sample - UP * 0.04, Mouth.Path.WORLD)
		query.hit_from_inside = true
		var hit := world.intersect_ray(query)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.80:
			continue
		var tile := hit.collider as Breakable
		if tile == null or (tile.family != "tile" and tile.get_meta("tag", "") != "floor"):
			continue
		var above := (hit.position as Vector3).y - base.y
		if above > rise and above <= 0.16:
			rise = above
	return rise


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	var before := marks.size()
	super(at, r, k, wait, single)
	if marks.size() <= before:
		return
	var q: Dictionary = marks.back()
	q["low"] = spec.form in ["rune", "raise"]
	q["side"] = _split
	if q.low:
		q.dir = UP
		q.exit = q.at + UP * 0.074


func burst() -> void:
	var at := ground(feet_point() + flat_aim() * float(cfg.blast_m))
	if not at.is_finite() or not sees(ev.tip, at + UP * 0.42):
		return
	for sign_: int in [-1, 1]:
		_split = sign_ * 0.27
		_point(at, float(cfg.burst_m), 0.69)
	_split = 0.0


func _choose(q: Dictionary, f: Fighter) -> VoxelPart:
	if f is Creature:
		return brushes(f, q.at + UP * 0.42, float(q.r) + 1.06)
	var result: VoxelPart
	var nearest := INF
	for p: VoxelPart in RuneTrap.shins_of(f):
		if not is_instance_valid(p) or p.severed or p.missing or p.freeze:
			continue
		if spec.form == "burst" and p.part_name != ("shinL" if float(q.side) < 0.0 else "shinR"):
			continue
		var d := p.global_position.distance_to(q.exit)
		if d < nearest and sees(q.exit, p.global_position):
			nearest = d
			result = p
	return result


func _press(q: Dictionary) -> void:
	for f: Fighter in others():
		var id := f.get_instance_id()
		if not eligible(f, q.single) or flat_gap(f, q.at) > q.r or q.seen.has(id):
			continue
		var both := spec.form == "burst" and locks.has(id)
		if struck.has(id) and not both:
			continue
		var p := _choose(q, f)
		if not is_instance_valid(p) or p.stone or p.frozen_until > VoxelPart.clock():
			continue
		var point := skin_at(f, q.exit) if f is Creature else p.to_global(UP * p.half_ext.y * (0.71 if not q.low else -0.58))
		if absf(point.y - q.at.y) > 1.72 or not sees(q.exit, point):
			continue
		if not q.low and Mouth.guarded(self, f, q.gate, point, "ice"):
			continue
		q.seen[id] = true
		if SpellHits.turned_by_ice(p, "stab", "ice"):
			note("turned", p)
			continue
		var d: Vector3 = UP if q.low else q.exit.direction_to(point)
		if both:
			if p in locks[id].parts or f is Creature:
				continue
			var h := blow(f, p, point, d, budget * 0.25, "ice", "stab")
			if h == null:
				continue
			h.set_meta(&"school_trial", true)
			h.set_meta(&"bone_safe", true)
			h.set_meta(&"depth_k", 0.41)
			eats(h, 0.032)
			note("other_knee", p)
		elif not chill(f, p, point, d, q.k, false):
			continue
		if not both:
			var span := control(f, float(cfg.lock_s))
			if span <= 0.0:
				continue
			locks[id] = {"f":f, "born":age, "parts":[], "until":VoxelPart.clock() + span, "base":q.at}
			kneel(f, span)
			note("bent", p)
		var s: Dictionary = locks[id]
		p.frozen_until = float(s.until)
		ClothLayer.frost(f, p, point, 0.94)
		s.parts.append(p)
		cue("ice_crack", point)


func unfold(q: Dictionary) -> void:
	q["end"] = age + (float(cfg.post_s) if spec.form in ["wall", "raise"] else 0.27)
	q["touched"] = false
	note("shard", q.exit)
	cue("ice_crack", q.exit)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if age < float(q.t) + 0.088:
		return
	if not q.touched:
		q.touched = true
		if ice == null:
			make_ice(float(cfg.patch_s))
		ice.pour(q.at, 0.79)
		_press(q)
	elif read and spec.form in ["wall", "raise"]:
		_press(q)


func _release_knee(id: int, why: String) -> void:
	var s: Dictionary = locks[id]
	locks.erase(id)
	for p: VoxelPart in s.parts:
		if is_instance_valid(p) and p.frozen_until == float(s.until):
			p.frozen_until = 0.0
	rise(id)
	note(why, id)


func after(_dt: float) -> void:
	for id: int in locks.keys():
		var s: Dictionary = locks[id]
		if not is_instance_valid(s.f) or not s.f.alive or VoxelPart.clock() >= float(s.until):
			_release_knee(id, "released")
			continue
		for p: VoxelPart in s.parts.duplicate():
			if not is_instance_valid(p) or p.severed or p.missing or p.frozen_until != float(s.until):
				s.parts.erase(p)
		if s.parts.is_empty():
			_release_knee(id, "released")


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	melt(at, r)
	for id: int in locks.keys():
		var s: Dictionary = locks[id]
		for part: VoxelPart in s.parts:
			if is_instance_valid(part) and at.distance_to(part.global_position) <= r + part.half_ext.length() and sees(at, part.global_position):
				_release_knee(id, "thawed")
				cue("steam_hiss", at)
				break
	for q: Dictionary in fields.duplicate():
		if near_door(q, at, r):
			finish(q)


func busy() -> bool:
	return super() or not locks.is_empty()


func retire() -> void:
	for id: int in locks.keys():
		_release_knee(id, "released")
	if ice != null:
		ice.let_go()
	super()


func details(out: Array) -> void:
	for q: Dictionary in fields:
		var u := clampf((age - float(q.t)) / 0.088, 0.0, 1.0)
		var tip: Vector3 = q.exit.lerp(q.at + UP * (0.78 if q.low else 0.44), u)
		Lip.lip(out, q.exit, q.dir, 0.41, age, 1.0)
		needle(out, tip, q.dir, 0.76 if not q.low else 1.21)
	for s: Dictionary in locks.values():
		for p: VoxelPart in s.parts:
			if is_instance_valid(p) and not p.severed:
				var at := p.to_global(UP * p.half_ext.y * 0.71)
				collar(out, at, p.global_basis.y, 0.143, age)
				Glass.cluster(out, at, UP, 0.157, 0.79, 1.0, 7)
