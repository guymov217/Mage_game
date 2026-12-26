extends RefCounted
## A moving goal on a short radius, never a position override. Sweep the
## next tangent for cover. A wall intervening early cancels the release.
const Hand := preload("res://scripts/duel/pairs/iron_hand.gd")
const UP := Vector3.UP


static func _wall(c: Node, f: Fighter, d: Vector3) -> Vector3:
	var best := float(c.cfg.wall_find_m)
	var at := f.torso.global_position
	var n := int(c.cfg.wall_rays)
	var result := d
	for j in n:
		var dir := d.rotated(UP, TAU * j / n)
		var line := PhysicsRayQueryParameters3D.create(at, at + dir * best, c.MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(line)
		if not hit.is_empty() and absf(hit.normal.y) < 0.3:
			result = dir
			best = at.distance_to(hit.position)
	return result


static func _release_dir(c: Node, q: Dictionary) -> Vector3:
	var d := Hand.aim(c)
	match c.spec.form:
		"wall":
			var approach: Vector3 = q.entry
			return -approach.normalized() if approach.length() > 0.55 else -c.flat_aim()
		"nova":
			var outward: Vector3 = q.direction.slide(UP)
			return d if outward.is_zero_approx() else outward.normalized()
		"rune": return _wall(c, q.link.f, d)
	return d


static func begin(c: Node, q: Dictionary) -> void:
	var f: Fighter = q.link.f
	if not c.source.alive or Knockback.guarded(f) or DuelDodge.passing(f) or q.link.part.freeze:
		return
	var share := clampf(float(c.home.room.yields(f)), 0.0, 1.0)
	var short := float(c.cfg.burst_k) if c.spec.form == "burst" else 1.0
	var duration := Tuning.f("combo.hammer_throw.spin_s") * short * float(c.home.room.dazes(f))
	var rest := 0.0 if f is Creature else float(c.cfg.release_s)
	if share <= 0.0 or duration < 0.088 or (not f is Creature and f.state != "stand"):
		return
	if not RuneTrap.claim_control(f, duration + rest):
		return
	if f is Creature:
		f.stagger = maxf(f.stagger, duration)
	else:
		f.fall(duration + rest)
		if f.state != "down":
			return
	var mid := Knockback.com(f)
	var d: Vector3 = mid - c.source.torso.global_position
	d = d.slide(UP).normalized()
	if d.is_zero_approx():
		d = c.flat_aim()
	var radius := minf(float(c.cfg.spin_m) * short, duration * Hand.cap(c) * 0.75 / TAU) * share
	var pivot := mid - d * radius
	q.spin = {"pivot":pivot, "d":d, "radius":radius, "start":c.age, "duration":duration,
		"strength":share, "short":short, "last":c.age, "path":[q.at], "last_dir":d}
	c.cue("hand_close", q.at)
	c.note("turns", int(c.told.get("turns", 0)) + 1)
	c.note("swing", pivot)


static func cancel(c: Node, q: Dictionary) -> void:
	if q.spin.is_empty():
		return
	var f: Fighter = q.link.f
	if is_instance_valid(f) and not f is Creature and f.state == "down":
		var remaining := float(q.spin.duration) - (float(c.age) - float(q.spin.start)) + float(c.cfg.release_s)
		if f.down_timer <= remaining + 0.052:
			f.down_timer = minf(f.down_timer, float(c.cfg.release_s))
	q.spin = {}
	if not c.retired and c.home.live():
		c.cue("hand_open", q.at)
		c.note("cut", q.at)


static func _let_go(c: Node, q: Dictionary) -> void:
	var f: Fighter = q.link.f
	var way := _release_dir(c, q)
	var speed := minf(Hand.cap(c), float(c.cfg.release_mps) * Tuning.f("combo.payload_share") * clampf(c.spec.power, 0.74, 1.15))
	speed *= float(q.spin.short) * float(q.spin.strength)
	var desired := (way + UP * float(c.cfg.launch_lift)).normalized() * speed
	var now := Knockback.com_velocity(f)
	# Brake the tangential motion first. Add only the capped release to
	# the parts that still belong to this body, preserving joint motion.
	var change := desired - now
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(change * part.mass)
	q.spin = {}
	c.cue("hand_open", q.at)
	c.tear(q, way)
	c.note("launched", desired)


static func step(c: Node, q: Dictionary, dt: float) -> void:
	var f: Fighter = q.link.f
	var p: VoxelPart = q.link.part
	var s: Dictionary = q.spin
	if not c.source.alive or p.freeze or DuelDodge.passing(f) or (not f is Creature and f.state != "down"):
		cancel(c, q)
		return
	var u := clampf((float(c.age) - float(s.start)) / float(s.duration), 0.0, 1.0)
	if u >= 1.0:
		_let_go(c, q)
		return
	if c.age - s.last >= float(c.cfg.watch_s):
		s.path.append(q.at)
		s.last = c.age
		if s.path.size() > 17:
			s.path.pop_front()
	var mid := Knockback.com(f)
	var v := Knockback.com_velocity(f)
	var radial: Vector3 = s.d.rotated(UP, TAU * u)
	var share := float(s.strength)
	var radius := float(s.radius)
	var spin := TAU / float(s.duration)
	var target: Vector3 = s.pivot + radial * radius + UP * float(c.cfg.lift_m) * share * sin(PI * u)
	var tangent := UP.cross(radial) * radius * spin
	var desired := (tangent + (target - mid) * float(c.cfg.stiffness)).limit_length(Hand.cap(c) * share)
	if not c.sees(mid, mid + desired * 0.094) or not c.sees(s.pivot, mid):
		cancel(c, q)
		c.note("cover", mid)
		return
	var dv := (desired - v).limit_length(float(c.cfg.spin_mps2) * dt * share)
	for part: VoxelPart in f.parts:
		if not is_instance_valid(part) or part.severed or part.missing or part.freeze:
			continue
		var gravity := UP * f.gravity * dt * part.gravity_scale * share
		var twist := UP.cross(part.global_position - mid) * spin * 0.51
		var local := (twist - (part.linear_velocity - v)).limit_length(5.1 * dt * share)
		part.apply_central_impulse((dv + gravity + local) * part.mass)
	# A second, equal and opposite, pair of impulses pulls on the actual
	# handle. The attached part leads, with no extra linear momentum.
	if p != f.torso:
		var pull := (tangent.normalized() - radial * 0.58 + UP * 0.76).normalized()
		var j := pull * p.mass * dt * share * float(c.cfg.grip_mps2)
		p.apply_central_impulse(j)
		f.torso.apply_central_impulse(-j)
