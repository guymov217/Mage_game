extends RefCounted
## The drawing and the cut share a single circular arc. Gold on the
## outward pass, folded edge on return. The clock never accelerates
## because a victim is nearby.
const UP := Vector3.UP


static func sample(m: Dictionary, t: float, cfg: Dictionary) -> Dictionary:
	var phase := (t - float(m.born)) / Tuning.f("combo.pendulum.period_s") + float(m.phase)
	var q := fposmod(phase, 1.0)
	var length := float(cfg.length_m) * float(m.scale)
	var chord := Tuning.f("combo.pendulum.arc_m") * float(m.scale)
	var angle := -asin(clampf(chord / maxf(0.01, 2.0 * length), 0.0, 0.96)) * cos(q * TAU)
	var radial: Vector3 = m.side * sin(angle) - UP * cos(angle)
	var tangent: Vector3 = m.side * cos(angle) + UP * sin(angle)
	var speed := sin(q * TAU)
	return {"at": m.at + radial * length, "radial": radial, "tangent": tangent, "angle": angle,
		"cutting": not m.dull and speed > 0.19, "speed": speed, "cycle": floori(phase), "phase": q}


static func crown(c: Node, foot: Vector3) -> Vector3:
	var at := foot + UP * float(c.cfg.high_m)
	var q := PhysicsRayQueryParameters3D.create(foot + UP * 0.15, at + UP * float(c.cfg.orb_m), c.MASK)
	var roof: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	if not roof.is_empty():
		at = roof.position - UP * float(c.cfg.orb_m)
	return at if at.y > foot.y + 0.72 else Vector3.INF


static func park(c: Node, m: Dictionary, at: Vector3) -> void:
	# The orb travels at the aimed height. Lift its pivot only on a
	# clear vertical line, never to the other side of a gallery.
	var foot: Vector3 = c.ground(at, 4.3)
	if foot.is_finite() and at.y < foot.y + float(c.cfg.high_m):
		var high := crown(c, foot)
		if high.is_finite() and c.sees(at, high):
			at = high
	m.at = at
	m.mode = "park"
	m.born = c.age
	m.end = c.age + Tuning.f("levitation.hang_s")
	m.last = Vector3.INF
	m.whistle = -1
	c.note("parked", at)


static func _hunt(c: Node, m: Dictionary) -> Vector3:
	var best := float(c.cfg.chase_m)
	var to: Vector3 = m.at
	for f: Fighter in c.others():
		if not f.alive or DuelDodge.passing(f) or (not f is Creature and c.friend(f)):
			continue
		var aim: Vector3 = c.skin_at(f, m.at)
		var gap: float = m.at.distance_to(aim)
		if gap >= best:
			continue
		var foot: Vector3 = c.ground(aim, 4.3)
		if not foot.is_finite():
			continue
		var high := crown(c, foot)
		if high.is_finite() and c.sees(m.at, high):
			best = gap
			to = high
	return to


static func _released(c: Node, m: Dictionary) -> bool:
	var hand: Caster = c.home.room.hand(c.ev.slot)
	if not is_instance_valid(hand) or not is_instance_valid(hand.input):
		return false
	var down: bool = hand.input.fire_held and hand.input.fire_hand == c.ev.hand
	if down and c.age >= float(c.cfg.park_s):
		m.held = true
	return m.held and not down


static func move(c: Node, m: Dictionary, dt: float) -> void:
	var a: Vector3 = m.at
	var b := a
	var stop := false
	match m.mode:
		"sail", "spread":
			b = a.move_toward(m.goal, float(c.cfg.drift_mps) * dt)
			stop = b.is_equal_approx(m.goal) or (m.mode == "sail" and _released(c, m))
		"tow":
			if c.ray.is_empty():
				stop = true
			else:
				var foot: Vector3 = c.ground(c.ray.to, 4.3)
				var goal := crown(c, foot) if foot.is_finite() else Vector3.INF
				if not goal.is_finite():
					goal = c.ray.to
				b = a.move_toward(goal, float(c.cfg.beam_mps) * dt)
		"follow":
			if c.age >= float(m.seek):
				m.goal = _hunt(c, m)
				m.seek = c.age + float(c.cfg.check_s)
			b = a.move_toward(m.goal, float(c.cfg.chase_mps) * dt)
		"coat":
			b = c.shoulder()
	var d := a.direction_to(b)
	if not d.is_zero_approx():
		var q := PhysicsRayQueryParameters3D.create(a, b + d * float(c.cfg.orb_m), c.MASK)
		var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			b = a + d * maxf(0.0, a.distance_to(hit.position) - float(c.cfg.orb_m))
			if m.mode != "coat":
				stop = true
	m.at = b
	if m.mode == "spread":
		c.tap_orb(m, d)
		if m.spent:
			return
	if m.mode == "sail" and c.tap_orb(m, d):
		if not m.spent:
			park(c, m, b)
		return
	if stop:
		park(c, m, b)


static func sweep(c: Node, m: Dictionary) -> void:
	var frame := sample(m, float(c.age), c.cfg)
	var at: Vector3 = frame.at
	var last: Vector3 = m.last if m.last.is_finite() else at
	m.last = at
	m.frame = frame
	if m.mode in ["sail", "spread"]:
		return
	if frame.cutting and int(m.whistle) != int(frame.cycle):
		m.whistle = frame.cycle
		c.whistle(at)
	if not frame.cutting or m.mode == "coat":
		return
	# A blade can graze a breakable but cannot hit through it. Actors on
	# the far side of a wall or on a floor below the pivot are safe.
	var q := PhysicsRayQueryParameters3D.create(m.at, at, c.MASK)
	var hit: Dictionary = c.get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		c.score(hit.collider, hit.position, frame.tangent)
		m.frame.at = hit.position
		m.last = hit.position
		return
	for f: Fighter in c.others():
		if DuelDodge.passing(f) or (not f is Creature and c.friend(f)):
			continue
		var id := f.get_instance_id()
		if int(m.taken.get(id, -99)) == int(frame.cycle) or c.left_for(f) <= 0.05:
			continue
		var r := float(c.cfg.edge_m) * float(m.scale)
		var limb: VoxelPart = c.brushes(f, at, r + last.distance_to(at))
		if limb == null:
			continue
		var tip := at
		if not at.is_equal_approx(last):
			tip = Geometry3D.get_closest_point_to_segment(limb.global_position, last, at)
		var lp := limb.to_local(tip).clamp(-limb.half_ext, limb.half_ext)
		var contact := limb.to_global(lp)
		if tip.distance_to(contact) > r or not c.sees(tip, contact):
			continue
		m.taken[id] = frame.cycle
		c.nick(f, limb, contact, frame.tangent, float(frame.speed))
