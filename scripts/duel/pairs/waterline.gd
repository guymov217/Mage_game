extends "res://scripts/duel/pairs/measured_cast.gd"
## The same depth is knee deep to a little wizard, treacherous on a turn
## to the large one. A dry step or a frozen surface ends both immediately.


func received(f: Fighter, p: VoxelPart, at: Vector3, _d: Vector3, _k: float) -> void:
	soak(f, p, at, false)
	var foot := ground(f.torso.global_position)
	if foot.is_finite() and spec.form != "beam":
		pool(foot, float(cfg.span_m))


func imbue() -> void:
	super()
	pool(feet_point(), float(cfg.span_m))


func setup_site(q: Dictionary) -> void:
	pool(q.at, q.r)
	if spec.form == "nova":
		for at: Vector3 in ring(5, float(cfg.ring_m)):
			pool(at, 1.22)
	q.end = age + (1.74 if spec.form in ["wall", "raise"] else 0.23)


func _under(f: Fighter) -> bool:
	var foot := Vector3(f.torso.global_position.x, f.ground_level, f.torso.global_position.z)
	if f is Creature:
		# Flying creatures do not update Fighter's stance ray. Test the
		# actual support, including raised ground, before a wade or skid.
		if not afloat(f).is_empty():
			return false
		foot = ground(f.torso.global_position)
		if not foot.is_finite():
			return false
	elif f.in_air():
		return false
	if not home.water_floor.wet_at(foot) or preload("res://scripts/duel/pairs/salt_ground.gd").boots(self, f):
		return false
	for patch: Dictionary in home.water_floor.pools:
		if float(patch.chill) <= 0.0 and home.water_floor._covers(foot, patch.at, patch.r):
			return true
	return false


static func sharp_turn(old: Vector3, now: Vector3) -> bool:
	if old.length() < 1.22 or now.length() < 1.22:
		return false
	return rad_to_deg(old.angle_to(now)) > Tuning.f("combo.water_size.slip_turn_deg")


func _stride_limit(q: Dictionary) -> float:
	return Tuning.f("combo.water_size.wade_mult") if q.k < 1.0 and _under(q.f) else 1.0


func on_size(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f
	if not mobile(f) or not _under(f):
		q.vel = Vector3.ZERO
		q["foam"] = false
		q.erase("slip")
		return
	q["foam"] = true
	if q.k < 1.0:
		if not f is Creature:
			f.slow(0.043, Tuning.f("combo.water_size.wade_mult"))
		if not told.has("wade"):
			note("wade", f)
		return
	var v := f.torso.linear_velocity.slide(UP)
	if q.has("slip"):
		if age < float(q.slip):
			carry(f, q.vel, 7.2, dt)
		return
	if age < float(q.get("sample", 0.22)) or q.has("used"):
		return
	q["sample"] = age + 0.119
	if sharp_turn(q.vel, v):
		q["used"] = true
		q["slip"] = age + 0.26
		q.vel = q.vel.normalized() * minf(Tuning.f("combo.max_push"), v.length())
		note("skid", f)
		flare(f.torso.global_position - UP * 0.63, 0.8)
	else:
		q.vel = v


func cold(at: Vector3, r: float) -> void:
	home.water_floor.contact("ice", at, r)
	disperse(at, r)
	for q: Dictionary in changes.values():
		if is_instance_valid(q.f) and flat_gap(q.f, at) <= r + 0.33:
			q.vel = Vector3.ZERO
			q.erase("slip")
			q["foam"] = false
			note("solid_footing", q.id)


func details(out: Array) -> void:
	for q: Dictionary in changes.values():
		if q.get("foam", false) and is_instance_valid(q.f) and is_instance_valid(q.f.torso):
			var at: Vector3 = q.f.torso.global_position
			at.y = q.f.ground_level
			Dial.foam(out, at, q.vel, q.k < 1.0, 0.0 if quiet else age)
