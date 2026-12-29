extends "res://scripts/duel/pairs/shade_body.gd"
## Three kinds of dark wisp. Only the swept contact pays the body damage.
## Fields can touch a new body once. A blocked or friendly body cannot seed one.
const Wisp := preload("res://scripts/duel/pairs/shadow_wisp.gd")
const Night := preload("res://scripts/duel/pairs/night_filament.gd")
const Brow := preload("res://scripts/duel/pairs/psychic_sight.gd")
var look := {"bright":false, "haze":false}
var mounts := []
var wave := Vector3.INF
var _scan_at := 0.0
var _beam_at := Vector3.INF
var _beam_next := 0.0
var _quiet := false
const WispBody := preload("res://scripts/duel/pairs/measure_body.gd")
var _wisp_hits := WispBody.Contacts.new()


func start() -> void:
	court.hits.landed.connect(_wisp_landed)
	_quiet = is_instance_valid(court.hud) and court.hud.reduce_motion
	super()


func release_look() -> Dictionary:
	return {"chunks":Night.INK, "sparks":[], "light":Color.BLACK, "n":12}


func busy() -> bool:
	return super() or not _wisp_hits.waiting.is_empty() or wave.is_finite() or not mounts.is_empty()


func targetable(f: Fighter) -> bool:
	return super(f) and WispBody.hostile(self, f) and not f.untouchable


# Story receipts recheck allegiance after the sweep reserved this body.
# targetable() would reject its own reservation in struck.
func eligible(f: Fighter, _self_ok := false) -> bool:
	return not retired and WispBody.hostile(self, f) and home.can_hit(f) and not f.untouchable and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func bolt() -> void:
	var p := throw_body("shadow", budget, _arrived.bind(1.0), Night.wisp.bind(look, spec.payload, _quiet),
		ev.tip, ev.aim_dir, by_size("wisp_mps"))
	if p != null:
		Wisp.launch(self, p)
		_launched(p)


func _launched(_p: SolidPieces.Piece) -> void: pass


func burst() -> void:
	wave = feet_point() + UP
	_bloom(wave, float(cfg.fan_m), "burst")
	cue("mud_out", wave)


func nova() -> void:
	wave = feet_point() + UP
	for spot: Vector3 in ring(8, float(cfg.nova_m) * 0.68):
		_bloom(spot + UP, float(cfg.bank_m), "nova")
	cue("mud_out", wave)


func stream_path(line: Dictionary) -> void:
	var h: Dictionary = line.hit
	if h.get("fighter") != null:
		touch_body(h.fighter, h.part, line.to, line.dir, 0.71)
	elif not h.is_empty() and age >= _beam_next and _beam_at.distance_to(line.to) > 0.74:
		_beam_next = age + 0.2
		_beam_at = line.to
		on_ground(line.to, 0.64)


func wall() -> void:
	posts = row(int(cfg.wall_n), maxf(1.91, spec.radius_m))
	for foot: Vector3 in posts:
		_bloom(foot + UP, float(cfg.wall_hit_m), "wall", float(cfg.arm_s))
	if not posts.is_empty():
		cue("mud_out", posts[posts.size() / 2])


func raise() -> void:
	rise = spot_ahead()
	if rise.is_finite():
		_bloom(rise + UP, float(cfg.raise_reach_m), "raise", float(cfg.arm_s))
		cue("mud_out", rise)


func stepped(f: Fighter, at: Vector3) -> void:
	var p := brushes(f, at + UP, float(cfg.rune_m) + 0.48) if f is Creature else f.torso
	if is_instance_valid(p):
		touch_body(f, p, p.global_position, at.direction_to(p.global_position), 0.88)


func imbue() -> void:
	super()
	_bloom(source.torso.global_position, 0.88, "coat")


func snag_grab(holder: Node, at: Vector3) -> void:
	if not retired and coat > 0.0:
		coat = 0.0
		_answer = coat_grab(holder, at)
		note("shed", at)


func answer(f: Fighter, p: VoxelPart, from: Vector3) -> void:
	touch_body(f, p, p.global_position, from.direction_to(p.global_position), 0.74)


func _arrived(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if p.cast == cast_id and p.caster == source and not p.has_meta(&"catcher_hold"):
		super(p, hit, k)


func on_ground(at: Vector3, k: float) -> void:
	_bloom(at, float(cfg.bank_m) * sqrt(k), "floor")


func _bloom(at: Vector3, radius: float, kind: String, delay := 0.0) -> void:
	if not at.is_finite() or mounts.size() >= 12:
		return
	var foot := ground(at + UP * 0.12)
	if not foot.is_finite():
		foot = at - UP
	var span := float(cfg.zone_s)
	if kind == "wall":
		span = spec.duration_s
	elif kind == "raise":
		span = float(cfg.raise_s)
	elif kind == "coat":
		span = coat
	var q := {"at":at, "foot":foot, "r":radius, "start":age, "kind":kind,
		"armed":age + delay, "end":age + span, "alive":true}
	mounts.append(q)
	plume(q)


func plume(_q: Dictionary) -> void: pass
func _rider(_f: Fighter, _p: VoxelPart, _h: HitEvent, _at: Vector3, _k: float) -> void: pass
func _after_contact(_f: Fighter, _at: Vector3, _k: float) -> void: pass
func _upkeep(_q: Dictionary) -> void: pass


func touch_body(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k: float) -> void:
	if retired or not targetable(f) or not is_instance_valid(part) or part.fighter != f or part.severed or part.missing or part.stone or part.freeze:
		return
	way = flat_aim() if way.is_zero_approx() else way.normalized()
	if warded(f, way, at, "shadow"):
		return
	var h := blow(f, part, at, way, budget * float(cfg.impact) * minf(k, 1.0), "shadow")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	if spec.payload == "psychic":
		h.set_meta(&"mind_cast", cast_id)
	_watch_wisp(h, f, part, {"at":h.point, "dir":way, "k":k})


func _watch_wisp(h: HitEvent, f: Fighter, part: VoxelPart, values: Dictionary) -> void:
	h.set_meta(&"gauge_body", true)
	var cells: int = (f as Creature).visual.cell_count() if f is Creature and trial_id <= 0 else 0
	_wisp_hits.watch(h, f, part, cells, self, values)


func _wisp_landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not _wisp_hits.waiting.has(h):
		return
	if not robe_contact(result):
		_wisp_hits.waiting.erase(h)
		return
	_wisp_hits.read(h, f, p, result)


# A return arc can itself add a new hit. Never append one during landed
# while HitQueue is still draining the previous step.
func _finish_wisps() -> void:
	for q: Dictionary in _wisp_hits.take(self):
		var f: Fighter = q.f
		if not WispBody.hostile(self, f) or not home.can_hit(f) or f.untouchable or DuelDodge.passing(f):
			continue
		var p: VoxelPart = q.p
		if q.has("arrival"):
			var stamp: Dictionary = q.h.get_meta(&"forge_arrival", {})
			p = stamp.get("receiver")
		if not is_instance_valid(p) or p.fighter != f or p.severed or p.missing or p.freeze or p.stone:
			continue
		if q.get("link", false):
			_link_reply(f, p, q)
		else:
			_deliver_wisp(f, p, q.h, q.at, q.dir, q.k)


func _link_reply(_f: Fighter, _p: VoxelPart, _q: Dictionary) -> void: pass


func _deliver_wisp(f: Fighter, part: VoxelPart, h: HitEvent, at: Vector3, way: Vector3, k: float) -> void:
	var forward := way.slide(UP).normalized()
	if forward.is_zero_approx():
		forward = flat_aim()
	if spec.form in ["bolt", "rune", "beam", "imbue"]:
		_bloom(at, float(cfg.bank_m) * sqrt(k), "touch")
	_rider(f, part, h, at, k)
	var power := clampf(sqrt(spec.power * k), 0.43, 1.0)
	var dv := maxf(Tuning.f("shadow.impact_floor"), float(cfg.shove_mps) * power)
	note("pressure", f.get_instance_id())
	pay_off_at(f, forward, dv / maxf(0.1, Tuning.f("knockback.gain_hit")), Night.powder(spec.payload), "shadow", part, at)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	_after_contact(f, at, k)


func _sweep() -> void:
	var t := minf(age / float(cfg.sweep_s), 1.0)
	var r := float(cfg.nova_m) if spec.form == "nova" else float(cfg.fan_m)
	for item: Array in near(wave, r * t):
		var p: VoxelPart = item[2]
		var d := (p.global_position - wave).slide(UP).normalized()
		if spec.form == "burst" and d.angle_to(flat_aim()) > deg_to_rad(float(cfg.fan_deg)):
			continue
		touch_body(item[0], p, p.global_position, d, 0.79)
	if t >= 1.0:
		wave = Vector3.INF


func _cross(q: Dictionary) -> void:
	if q.kind not in ["wall", "raise"] or age < float(q.armed):
		return
	for item: Array in near(q.at, q.r):
		var p: VoxelPart = item[2]
		var dir := flat_aim()
		if q.kind == "raise":
			dir = (q.at as Vector3).direction_to(p.global_position)
		touch_body(item[0], p, p.global_position, dir, 0.83)


func work(dt: float) -> void:
	if retired:
		return
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		snag_grab(source.grabbed_by, source.torso.global_position)
	_finish_wisps()
	super(dt)
	Wisp.travel(self, look)
	var scan := age >= _scan_at
	if scan:
		_scan_at = age + 0.042
	if wave.is_finite():
		_sweep()
	for q: Dictionary in mounts.duplicate():
		if q.kind == "coat" and coat > 0.0 and is_instance_valid(source) and is_instance_valid(source.torso):
			q.at = source.torso.global_position
			q.foot = feet_point()
		if age >= float(q.end) or (q.kind == "coat" and coat <= 0.0) or not q.alive:
			mounts.erase(q)
			continue
		_upkeep(q)
		if scan and q.alive:
			_cross(q)
	if rise.is_finite() and age >= float(cfg.raise_s):
		rise = Vector3.INF


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in mounts:
		if q.alive and q.kind in ["wall", "raise"] and near_flat(q.at, at, q.r):
			return q.foot
	return Vector3.INF


func felt(school: String, at: Vector3, r: float, _energy: float, from: Vector3) -> void:
	if school == "light":
		Wisp.bend(self, look, at, r, from)


func lit_segment(a: Vector3, b: Vector3, width: float, _skin: Fighter) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			Wisp.bend(self, look, Geometry3D.get_closest_point_to_segment(p.pos, a, b), width, a)


func retire() -> void:
	_wisp_hits.waiting.clear()
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_wisp_landed):
		court.hits.landed.disconnect(_wisp_landed)
	super()
	wave = Vector3.INF
	mounts.clear()


func paint(out: Array) -> void:
	Night.draft(out, self, _quiet)
