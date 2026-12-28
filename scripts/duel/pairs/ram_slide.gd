extends RefCounted
## Slide with the body. Damage follows measured floor travel and a limb actually
## brushing the ground. The decaying burst never teleports or extends a fall.

const Ice := preload("res://scripts/duel/pairs/crystal.gd")
const Boots := preload("res://scripts/duel/pairs/wind_step.gd")
const UP := Vector3.UP
const TAG := &"ram_skidding"


static func speed(c: Node) -> float:
	return minf(Tuning.f("combo.max_push"), float(c.home.room.limits().dv_mps))


static func floor_at(c: Node, f: Fighter) -> Vector3:
	var origin := f.torso.global_position
	var foot: Vector3 = c.ground(origin + UP * 0.21, maxf(3.0, f.torso_y + 1.75))
	if not foot.is_finite() or origin.y - foot.y > f.torso_y + 0.33:
		return Vector3.INF
	return foot


static func slick(c: Node, at: Vector3) -> bool:
	return c.home.soaked(at) or not Ice.mirrors(c.home, at, 0.52, 1).is_empty()


static func start(c: Node, f: Fighter, d: Vector3, k: float) -> void:
	if f.has_meta(TAG) or Boots.anchored(c, f) or Knockback.guarded(f) or DuelDodge.passing(f):
		return
	var floor_ := floor_at(c, f)
	if not floor_.is_finite():
		return
	var wet := slick(c, floor_)
	var target := minf(speed(c), float(c.cfg.skid_mps) * clampf(sqrt(float(c.spec.power) * k), 0.65, 1.05))
	var duration := float(c.cfg.slick_s if wet else c.cfg.travel_s)
	var q := {"f": f, "d": d, "last": floor_, "start": c.age, "next": c.age + Tuning.f("combo.skid.tick_s"),
		"duration": duration, "speed": target, "cuts": 0, "travel": 0.0, "grace": false, "wet": wet, "leaned": false}
	c.slides.append(q)
	f.set_meta(TAG, c.get_instance_id())
	c.note("skid", f.get_instance_id())
	c.note("slick" if wet else "rough", duration)


static func release(c: Node, q: Dictionary, reason: String) -> void:
	c.slides.erase(q)
	if is_instance_valid(q.f) and q.f.get_meta(TAG, 0) == c.get_instance_id():
		q.f.remove_meta(TAG)
	if not c.retired and reason != "":
		c.note(reason, q.last)


static func _bruise(c: Node, f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, reason: String) -> void:
	if not is_instance_valid(p) or p.severed or p.missing:
		return
	var h: HitEvent = c.blow(f, p, at, d, c.budget * k, "metal")
	if h != null:
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"ram_scrape", reason)
		c.eats(h, float(c.cfg.scrape_m))
		c.note(reason, p.part_name)


static func _scuff(c: Node, q: Dictionary, floor_: Vector3) -> void:
	var f: Fighter = q.f
	var target: VoxelPart
	var height := 0.24 * maxf(1.0, f.S)
	var at := Vector3.ZERO
	# A folded shoulder can be lower than a knee. Test the oriented boxes.
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p == f.head:
			continue
		var dir := (p.global_basis.inverse() * -UP).normalized()
		var local := dir.sign() * p.half_ext
		for axis in 3:
			if absf(dir[axis]) < 0.16:
				local[axis] *= 0.2
		var point := p.to_global(local)
		var gap := absf(point.y - floor_.y)
		if gap < height and c.sees(point + UP * 0.09, floor_ + UP * 0.09):
			target = p
			at = point
			height = gap
	if target == null:
		return
	q.cuts += 1
	_bruise(c, f, target, at, (-q.d + UP * 0.32).normalized(), float(c.cfg.scrape_k), "scrape")


static func _lean(c: Node, q: Dictionary, f: Fighter) -> void:
	q.leaned = true
	if f is Creature or f.state != "stand" or f.in_air() or f.keep_feet_t > 0.0 or Knockback.guarded(f):
		return
	var duration := 0.32 * clampf(c.home.room.dazes(f), 0.0, 1.0)
	if duration <= 0.0 or not RuneTrap.claim_control(f, duration):
		return
	f.fall(duration)
	if f.state == "down":
		# Turn onto a side instead of piling another upward kick onto the slug.
		var turn: Vector3 = q.d
		f.torso.apply_torque_impulse(turn * f.torso.mass * 0.043)
		c.note("lean", f.get_instance_id())


static func _stop(f: Fighter, d: Vector3) -> void:
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
			var v := clampf(p.linear_velocity.dot(d), 0.0, Tuning.f("combo.max_push"))
			p.apply_central_impulse(-d * p.mass * v)


static func anchor(c: Node, q: Dictionary) -> void:
	if is_instance_valid(q.f):
		_stop(q.f, q.d)
	release(c, q, "anchored")


static func step(c: Node, q: Dictionary, dt: float) -> void:
	if not is_instance_valid(q.f) or not c.home.can_hit(q.f) or q.f.get_meta(TAG, 0) != c.get_instance_id():
		release(c, q, "")
		return
	var f: Fighter = q.f
	var time := float(c.age) - float(q.start)
	if time >= float(q.duration) or Boots.anchored(c, f) or DuelDodge.passing(f) or (not f is Creature and f.state == "rising"):
		release(c, q, "coasted")
		return
	var foot := floor_at(c, f)
	var d: Vector3 = q.d
	var now := Knockback.com_velocity(f).dot(d)
	if not foot.is_finite() or (time > 0.124 and now < Tuning.f("combo.skid.stop_speed")):
		release(c, q, "slowed")
		return
	if not c.thing_ahead(f, d, 0.39 + maxf(0.0, now) * dt).is_empty():
		if now > Tuning.f("combo.skid.stop_speed"):
			_bruise(c, f, f.torso, f.torso.global_position + d * 0.083, -d, float(c.cfg.wall_k), "wall_bump")
		_stop(f, d)
		release(c, q, "wall_stop")
		return
	if not q.leaned and time > 0.035 and now > 1.52:
		_lean(c, q, f)
	var effort := 1.0 - smoothstep(0.11, float(q.duration), time)
	var goal := minf(speed(c), float(q.speed) * (0.36 + effort * 0.64))
	# Approach through impulses, retaining lateral input. Never refill a stopped slide.
	if now < goal:
		var want := f.torso.linear_velocity.slide(UP)
		var push := minf(goal - now, maxf(0.0, speed(c) - want.dot(d)))
		if not c.carry(f, want + d * push, 12.0 * Tuning.f("combo.payload_share"), dt):
			release(c, q, "wall_stop")
			return
	var delta := foot - (q.last as Vector3)
	var progress := delta.dot(d)
	if delta.length() > 0.91:
		release(c, q, "coasted")
		return
	if progress > 0.055:
		q.travel += progress
		c.tracks.append({"a": q.last, "b": foot, "t": c.age, "wet": q.wet})
		c.home.scar.mark(foot, 0.114, "soil")
		q.last = foot
		c.note("track", q.travel)
	if float(c.age) >= float(q.next) and int(q.cuts) < int(c.cfg.scrape_n) and float(q.travel) > 0.085 * (int(q.cuts) + 1) and now > Tuning.f("combo.skid.stop_speed"):
		q.next = c.age + Tuning.f("combo.skid.tick_s")
		_scuff(c, q, foot)
