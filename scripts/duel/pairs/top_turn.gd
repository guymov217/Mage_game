extends RefCounted
## A tangential push about the trunk plus a short counter to gravity.
## The actor's own controller receives a bounded reel. No direct pose
## warps, persistent gravity changes, camera writes or pen edits.
const UP := Vector3.UP


static func start(c: Node, f: Fighter, p: VoxelPart, wound: Vector3, way: Vector3) -> void:
	if not f.alive or not is_instance_valid(f.torso) or Knockback.guarded(f):
		return
	var strength := clampf(float(c.home.room.yields(f)), 0.0, 1.0)
	var duration := minf(float(c.cfg.spin_s), Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share"))
	duration *= clampf(float(c.home.room.dazes(f)), 0.0, 1.0)
	if duration <= 0.02 or strength <= 0.0 or not RuneTrap.claim_control(f, duration):
		return
	var at := f.torso.global_position
	var arm := (wound - at).slide(UP)
	var side := signf(arm.cross(way).y)
	if is_zero_approx(side):
		side = 1.0 if c.ev.hand == 0 else -1.0
	var power := clampf(float(c.spec.power), 0.46, 1.2)
	var k := float(c.cfg.burst_k) if c.spec.form == "burst" else 1.0
	var rate := deg_to_rad(float(c.cfg.spin_dps)) * power * k * strength
	var cap := deg_to_rad(float(c.cfg.angle_deg))
	var angle := minf(cap, rate * duration * 0.76)
	var rise := minf(duration * 0.76, angle / maxf(rate, 0.001))
	var roll := Vector3.ZERO
	if c.spec.form == "rune":
		roll = c.flat_aim() * side * deg_to_rad(float(c.cfg.rune_roll_deg)) * strength
	var zero: Vector3 = arm.normalized() if not arm.is_zero_approx() else -c.flat_aim()
	c.tops.append({"f": f, "p": p, "local": p.to_local(wound), "id": f.get_instance_id(), "start": at, "at": at,
		"born": c.age, "end": c.age + duration, "next": c.age, "strength": strength, "rise": rise,
		"turn": side * angle, "rate": side * rate, "roll": roll, "zero": zero, "begun": false,
		"sent": 0, "orbit": Vector3.INF})
	c.note("spin", int(c.told.get("spin", 0)) + 1)
	c.cue("charge_hum_rise", at)


## Check the real oriented bounds of the head, torso and outstretched
## arms. Starting with one's toes on the floor does not count as a grab.
static func _braced(c: Node, f: Fighter, at: Vector3) -> bool:
	if is_instance_valid(f.grabbed_by):
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = c.MASK
	var box := BoxShape3D.new()
	q.shape = box
	var space: PhysicsDirectSpaceState3D = c.get_world_3d().direct_space_state
	var gap := float(c.cfg.wall_probe_m)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.severed or p.missing or p.global_position.y < at.y - 0.34:
			continue
		box.size = (p.half_ext + Vector3(gap, 0.018, gap)) * 2.0
		q.transform = p.global_transform
		if not space.intersect_shape(q, 1).is_empty():
			return true
	return false


static func _begin_pose(f: Fighter, s: Dictionary) -> void:
	s.begun = true
	if f is Creature:
		return
	f.reel_turn = s.turn
	f.reel_turn_s = float(s.end) - float(s.born)
	f.reel_turn_t = f.reel_turn_s
	f.reel_turn_rise = s.rise
	if not s.roll.is_zero_approx():
		f.reel_tilt = s.roll
		f.reel_tilt_s = f.reel_turn_s
		f.reel_tilt_t = f.reel_turn_s
		f.reel_tilt_rise = 0.43


static func step(c: Node, s: Dictionary, dt: float) -> bool:
	if not is_instance_valid(s.f) or not s.f.alive or c.age >= float(s.end):
		return false
	var f: Fighter = s.f
	if not is_instance_valid(f.torso) or not c.home.can_hit(f) or DuelDodge.passing(f):
		return false
	if not f is Creature and f.state != "stand":
		return false
	var at := f.torso.global_position
	s.at = at
	if c.age >= float(s.next):
		s.next = float(c.age) + float(c.cfg.check_s)
		if _braced(c, f, at):
			c.note("braced", at)
			c.cue("brand_clang", at)
			return false
	if not s.begun:
		_begin_pose(f, s)
	var t := float(c.age) - float(s.born)
	# After the allowed arc the joints return naturally while still aloft.
	var omega := float(s.rate) if t < float(s.rise) else 0.0
	var centre := ((s.start as Vector3) - at).slide(UP) * 5.1
	var dy := float(s.start.y) + float(c.cfg.float_m) * float(s.strength) - at.y
	var desired := centre.limit_length(1.6) + UP * clampf(dy * 6.2, -1.2, 3.3)
	var gain := minf(1.0, dt * float(c.cfg.drive_hz))
	if not f is Creature:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.freeze or p.severed or p.missing:
			continue
		var tangent := UP.cross(p.global_position - at) * omega
		var dv := (desired + tangent.limit_length(2.35) - p.linear_velocity) * gain
		dv.y += f.gravity * p.gravity_scale * dt
		p.apply_central_impulse(dv.limit_length(dt * 54.0) * p.mass * float(s.strength))
		if p == f.torso and not is_zero_approx(omega):
			var dw := clampf(omega - p.angular_velocity.y, -4.5, 4.5) * gain
			Knockback._spin(p, UP * dw)
	_necklace(c, s, t)
	if c.spec.form == "raise":
		var radial: Vector3 = s.zero.rotated(UP, signf(float(s.rate)) * TAU * t / float(c.cfg.orbit_s))
		var pos := at + radial * float(c.cfg.orbit_m) + UP * 0.13 * sin(11.0 * t)
		s.orbit = pos if c.sees(at, pos) else Vector3.INF
	return true


## New beads leave the cut on a widening spiral. Old world positions
## stay fixed as the wizard turns and the next bead gets thrown clear.
static func _necklace(c: Node, s: Dictionary, t: float) -> void:
	var n := int(c.cfg.bead_n)
	var count := mini(n, 1 + floori(t * n / (0.83 * (float(s.end) - float(s.born)))))
	while int(s.sent) < count:
		var u := float(s.sent) / maxf(1.0, n - 1.0)
		var angle := signf(float(s.rate)) * TAU * u * 1.2
		var wound: Vector3 = s.at
		if is_instance_valid(s.p) and not s.p.severed and not s.p.missing:
			wound = s.p.to_global(s.local)
		var p: Vector3 = s.start + s.zero.rotated(UP, angle) * (0.35 + u * 0.56)
		p.y = lerpf(wound.y, float(s.start.y) + 0.26, minf(1.0, 4.0 * u))
		p = wound.lerp(p, minf(1.0, 8.0 * u))
		if c.sees(wound, p):
			c.pearls.append({"id": s.id, "at": p, "born": c.age, "fall": s.end,
				"end": minf(float(s.end) + 0.31, float(c.age) + float(c.cfg.bead_s)), "i": s.sent})
		s.sent += 1


static func release(s: Dictionary) -> void:
	if not is_instance_valid(s.f) or not s.begun:
		return
	var f: Fighter = s.f
	# A new reaction belongs to its own hit. Do not erase it.
	if not f is Creature:
		if is_equal_approx(f.reel_turn, float(s.turn)) and is_equal_approx(f.reel_turn_s, float(s.end) - float(s.born)):
			f.reel_turn_t = 0.0
		if not s.roll.is_zero_approx() and f.reel_tilt.is_equal_approx(s.roll):
			f.reel_tilt_t = 0.0
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.freeze or p.missing or p.severed:
			continue
		if p.linear_velocity.y > 0.0:
			p.apply_central_impulse(-UP * minf(p.linear_velocity.y, 3.3) * p.mass)
		if p == f.torso and p.angular_velocity.y * float(s.rate) > 0.0:
			var dw := signf(float(s.rate)) * minf(absf(p.angular_velocity.y), absf(float(s.rate)))
			Knockback._spin(p, -UP * dw)
