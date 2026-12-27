extends "res://scripts/duel/pairs/psychic_gaze.gd"
## Effective eye contact only for the caster who is holding the line.
## Nothing turns the camera, steers the wand or attracts the body.
const Art := preload("res://scripts/duel/pairs/gaze_lock_art.gd")
const LOCK := &"held_gaze"
var links := []


func core() -> Color:
	return Art.IRIS


func flight(t: float, speed: float) -> Array:
	var out := super(t, speed)
	Art.flight(out, t)
	return out


func busy() -> bool:
	return not links.is_empty() or super()


func _visible(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or not is_instance_valid(source) or not source.alive or DuelDodge.passing(f):
		return false
	var eye := Sight.point(f)
	var other := Sight.point(source)
	return eye.is_finite() and other.is_finite() and sees(eye, other)


func allows(f: Fighter, caster: Fighter) -> bool:
	if not is_instance_valid(caster) or caster != source or not _visible(f):
		return false
	for q: Dictionary in links:
		if q.f == f and age < q.ends and is_instance_valid(q.p) and not q.p.severed and not q.p.missing:
			return true
	return false


func gazed(f: Fighter, brow: VoxelPart, at: Vector3, first: bool) -> void:
	if not first:
		for q: Dictionary in links:
			if q.f == f:
				q.last = age
		return
	if not _visible(f) or f.has_meta(LOCK) or Knockback.guarded(f) or brow.freeze:
		return
	var strength := clampf(spec.power * Tuning.f("combo.payload_share"), 0.37, 0.77)
	var duration := Tuning.f("combo.gaze_lock.s") * minf(1.0, strength * 1.83) * float(home.room.dazes(f))
	if spec.form == "burst":
		duration *= float(cfg.burst_k)
	if duration <= 0.0 or not RuneTrap.claim_control(f, duration):
		note("immune", f)
		return
	var q := {"f":f, "p":brow, "start":age, "ends":age + duration, "strength":strength, "last":age,
		"eye":at, "to":Sight.point(source), "dir":at.direction_to(Sight.point(source))}
	f.set_meta(LOCK, self)
	links.append(q)
	note("lock", f)
	cue("hand_close", at)


func _remove(q: Dictionary) -> void:
	if is_instance_valid(q.f) and q.f.has_meta(LOCK) and is_same(q.f.get_meta(LOCK), self):
		q.f.remove_meta(LOCK)


func _exit_tree() -> void:
	for q: Dictionary in links:
		_remove(q)
	super()


func _let_go(q: Dictionary, reason: String) -> void:
	_remove(q)
	links.erase(q)
	if not retired and home.live():
		splash(q.eye, UP, 9, 1.83, 0.042, [Art.IRIS, Lens.PEARL], 0.84)
		cue("hand_open", q.eye)
	note(reason, q.eye)


func _turn(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f
	var p: VoxelPart = q.p
	if age >= q.ends:
		_let_go(q, "released")
		return
	if not _visible(f) or not is_instance_valid(p) or p.severed or p.missing or p.freeze or (not f is Creature and f.state != "stand"):
		_let_go(q, "broken")
		return
	if spec.form == "beam" and (held < 0.0 or age - q.last > float(cfg.beam_grace_s)):
		_let_go(q, "unheld")
		return
	var eye := Sight.point(f)
	var to := Sight.point(source)
	q.eye = eye
	q.to = to
	q.dir = eye.direction_to(to)
	# A capped yaw torque only at the neck. Limit anatomical rotation
	# relative to the trunk. Never use body translation or camera yaw.
	var relative := clampf(angle_difference(f.torso.global_rotation.y, atan2(q.dir.x, q.dir.z)), -float(cfg.jaw_turn_rad), float(cfg.jaw_turn_rad))
	var remaining := angle_difference(p.global_rotation.y, f.torso.global_rotation.y + relative)
	var desired := clampf(remaining * float(cfg.turn_gain), -float(cfg.turn_mps), float(cfg.turn_mps))
	var turn := clampf(desired - p.angular_velocity.y, -float(cfg.turn_mps), float(cfg.turn_mps))
	var gain := dt * float(cfg.torque_k) * float(q.strength) * float(home.room.yields(f))
	p.apply_torque_impulse(UP * turn * gain * minf(p.mass, 4.5))
	told["torque"] = maxf(float(told.get("torque", 0.0)), absf(turn * gain))


func work(dt: float) -> void:
	super(dt)
	for q: Dictionary in links.duplicate():
		_turn(q, dt)


func retire() -> void:
	super()
	for q: Dictionary in links.duplicate():
		_let_go(q, "released")


func felt(school: String, at: Vector3, r: float, energy: float, from: Vector3) -> void:
	super(school, at, r, energy, from)
	if retired or school not in ["light","arcane"]:
		return
	for q: Dictionary in links.duplicate():
		var near_eye := Geometry3D.get_closest_point_to_segment(at, q.eye, q.to)
		if near_eye.distance_to(at) <= r + float(cfg.thread_m) and sees(at, near_eye):
			_let_go(q, "unbound")


func lit_segment(a: Vector3, b: Vector3, width: float, skin: Fighter) -> void:
	super(a, b, width, skin)
	for q: Dictionary in links.duplicate():
		var points := Geometry3D.get_closest_points_between_segments(a, b, q.eye, q.to)
		if q.f == skin or points[0].distance_to(points[1]) <= width + float(cfg.thread_m):
			_let_go(q, "unbound")


func paint(out: Array) -> void:
	super(out)
	Art.paint(self, out)


func glows() -> Array:
	if not links.is_empty():
		return [{"at":links[0].eye, "c":Art.IRIS, "e":1.11, "r":1.59}]
	return []
