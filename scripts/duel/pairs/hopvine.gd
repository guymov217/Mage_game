extends "res://scripts/duel/pairs/waxing_flight.gd"
## Size + Life. The travelling seed uses the same measured carrier and
## per-section receipt as the other growing solids.
const Sprig := preload("res://scripts/duel/pairs/hopvine_art.gd")
const Step := preload("res://scripts/duel/pairs/hopvine_step.gd")
const Stitch := preload("res://scripts/duel/pairs/life_suture.gd")
var knots := {}
var sewn := {}
var trial_room: CreatureDirector


func start() -> void:
	super()
	_check_scales = true
	court.hits.landed.connect(_measure_reply)
	court.hits.landed.connect(_later)
	if is_instance_valid(Knockback.current):
		Knockback.current.pushed.connect(_push)
	if trial_id > 0:
		trial_room = home.room.d
		trial_room.impact_landed.connect(_trial_counter)
	cue("vine_out", ev.tip)


func eligible(f: Fighter, single := 0) -> bool:
	return is_instance_valid(f) and not f.is_queued_for_deletion() and is_instance_valid(source) and not source.is_queued_for_deletion() and super(f, single)


func burst() -> void:
	_point(feet_point(), float(cfg.burst_m), 0.86, float(cfg.burst_delay_s))


func _stage(q: Dictionary) -> void:
	super(q)
	if spec.form == "burst":
		var growth := clampf((age - q.t) / float(cfg.burst_grow_s), 0.0, 1.0)
		q.r = float(q.peak) * growth
		q.radius = q.r
		q.measure = ratio(growth)


func _sweep(q: Dictionary) -> void:
	super(q)
	if q.single != 0 or spec.form == "imbue":
		return
	for f: Fighter in others():
		if not Stitch.friendly(self, f) or flat_gap(f, q.at) > float(q.r):
			continue
		var foot := leg(f)
		if is_instance_valid(foot) and absf(foot.global_position.y - q.at.y) <= float(cfg.mend_height_m) and sees(q.at + UP * 0.1, foot.global_position):
			_mend(f, foot.global_position)


func _mend(f: Fighter, at: Vector3) -> void:
	if not Stitch.friendly(self, f) or f.is_queued_for_deletion() or not home.can_hit(f) or sewn.has(f.get_instance_id()):
		return
	for p: VoxelPart in Stitch.wounds(f, at):
		if p.is_queued_for_deletion() or SpellHits.cauterized(p) or p.artery > 0.0 or p.bleed <= 0.0:
			continue
		if p.bleed <= float(cfg.stitch_bleed) * Tuning.f("combo.payload_share") and Stitch.close(p):
			sewn[f.get_instance_id()] = true
			note("stitched", p.part_name)
			cue("root_creep", p.global_position)
			return


func _impact(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, frac: float, frozen: bool) -> bool:
	if not is_instance_valid(p) or p.is_queued_for_deletion() or p.missing or p.severed or p.fighter != f:
		return false
	if Stitch.friendly(self, f):
		_mend(f, at)
		return false
	return super(f, p, at, way, frac * load_k(level), frozen)


func _measure_reply(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if not is_instance_valid(p) or p.is_queued_for_deletion() or result.get("deflected", false) or result.get("refused", false):
		_measure_hits.waiting.erase(h)
		return
	super(h, f, p, result)


func _held_contact(h: HitEvent) -> bool:
	var stamp: Dictionary = h.get_meta(&"forge_arrival", {})
	var limb: VoxelPart = stamp.get("receiver")
	return stamp.is_empty() or (is_instance_valid(limb) and not limb.is_queued_for_deletion())


func _drive_pressure(f: Fighter, p: VoxelPart, at: Vector3, flat: Vector3, k: float, push: float) -> void:
	# Deliver our own recoil before arming the later-push listener.
	var mass := Knockback.body_mass(f)
	if f is Creature:
		mass = minf(mass, Knockback.body_mass(source)) * home.room.yields(f)
	Knockback.push_only(f, mass * push / maxf(0.1, Tuning.f("knockback.gain_hit") * Knockback.school_k("size")), flat, at, "size")
	note("paid_off", f)
	note("pressure", f.get_instance_id())
	note("scale_hit", k)
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	body_affected.emit(f)
	_bind(f, p, at, flat, k)


func _bind(f: Fighter, p: VoxelPart, at: Vector3, flat: Vector3, k: float) -> void:
	if not eligible(f) or f.has_meta(Step.STEP) or f.has_meta(Step.DASH) or f.has_meta(Step.BOOT) or _burning(f):
		return
	var legs := [p] if f is Creature else RuneTrap.shins_of(f).filter(func(x): return not x.missing and not x.freeze)
	if legs.is_empty():
		return
	var full := k >= float(cfg.bind_scale) and (f is Creature or legs.size() == 2)
	if not full:
		legs.sort_custom(func(a, b): return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
		legs.resize(1)
	var span := control(f, float(cfg.hold_s if full else cfg.trip_s))
	if span <= 0.0:
		return
	var q := Step.new(self, f, legs, full, span)
	knots[f.get_instance_id()] = q
	if not full and not f is Creature:
		var foot: VoxelPart = legs[0]
		foot.apply_central_impulse((UP - flat) * foot.mass * float(cfg.trip_mps))
	cue("root_grab", q.centre())
	note("coil" if full else "trip", span)


func _burning(f: Fighter) -> bool:
	return not f is Creature and (Fire.is_burning(f) or (ClothLayer.on() and ClothLayer.burning(f)))


func _push(f: Fighter, info: Dictionary) -> void:
	if retired or not is_instance_valid(f):
		return
	var q: Step = knots.get(f.get_instance_id())
	if q != null and q.full and age > q.born and float(info.dv) >= float(cfg.push_threshold) and not info.get("warded", false):
		q.tipped = true


func _trial_counter(h: HitEvent, f: Creature, p: VoxelPart, result: Dictionary, trial: int) -> void:
	if trial != trial_id:
		_later(h, f, p, result)


func _later(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if retired or not is_instance_valid(f) or not robe_contact(res) or res.get("blocked", false) or res.get("stopped", false):
		return
	var q: Step = knots.get(f.get_instance_id())
	if q == null or not q.valid():
		return
	if h.school == "fire" or h.kind == "burn" or (h.kind == "cut" and p in q.limbs):
		_snap(q, "cut" if h.kind == "cut" else "burned")


func _snap(q: Step, reason: String) -> void:
	var at := q.centre()
	_release(q)
	splash(at, UP, 14, 2.1, 0.059, Sprig.DRY if reason == "burned" else Sprig.GREEN, 0.6)
	cue("vine_snap", at)
	note(reason, at)


func _release(q: Step) -> void:
	knots.erase(knots.find_key(q))
	q.release()


func upkeep(dt: float) -> void:
	for q: Step in knots.values():
		if not q.valid():
			_release(q)
		elif _burning(q.f):
			_snap(q, "burned")
		elif q.tipped and not q.f is Creature:
			var left := q.end - age
			_snap(q, "toppled")
			q.f.fall(minf(left, float(cfg.fall_s)))
		else:
			q.propel(dt)
	if coat > 0.0:
		_mend(source, source.torso.global_position)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and _original_body(p) and sees(p.pos, p.pos + p.vel * get_physics_process_delta_time() * 2.5):
			var ally := meet_friend(p)
			if not ally.is_empty():
				_mend(ally.fighter, ally.at)


func extra() -> bool:
	return not knots.is_empty()


func stop_all() -> void:
	if is_instance_valid(trial_room) and trial_room.impact_landed.is_connected(_trial_counter):
		trial_room.impact_landed.disconnect(_trial_counter)
	if is_instance_valid(court) and is_instance_valid(court.hits) and court.hits.landed.is_connected(_later):
		court.hits.landed.disconnect(_later)
	if is_instance_valid(Knockback.current) and Knockback.current.pushed.is_connected(_push):
		Knockback.current.pushed.disconnect(_push)
	for q: Step in knots.values():
		_release(q)
	pops.clear()


func free_life_bond(f: Fighter) -> bool:
	var q: Step = knots.get(f.get_instance_id())
	if q == null or not q.valid():
		return false
	_snap(q, "cut")
	return true


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	disperse(at, r)
	for q: Step in knots.values():
		if q.valid() and q.centre().distance_to(at) <= r + float(cfg.cut_pad_m):
			_snap(q, "burned")


func shatter(_at: Vector3, _r: float) -> void: pass


# The generic blade callback also admits heavy blunt earth and metal.
func hopvine_edge(from: Vector3, at: Vector3, r: float) -> void:
	if retired:
		return
	disperse(at, r)
	for q: Step in knots.values():
		if not q.valid():
			continue
		for p: VoxelPart in q.limbs:
			var near := Geometry3D.get_closest_point_to_segment(p.global_position, from, at) if from.is_finite() else at
			if near.distance_to(p.global_position) <= r + float(cfg.cut_pad_m):
				_snap(q, "cut")
				break


func release_look() -> Dictionary:
	return {"chunks":Sprig.GREEN, "sparks":Sprig.DRY, "light":Sprig.GOLD, "n":14}


func _picture(t: float, _v: float, lens: Dictionary) -> Array:
	return Sprig.seed(lens.k, 0.0 if quiet else t)


func paint(out: Array) -> void:
	Sprig.show(self, out)
