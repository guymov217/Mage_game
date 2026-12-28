extends RefCounted
## The gap between doors can contain a wall. Neither the entry nor any
## part of the announced landing corridor can contain one. Fail closed.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const Transit := preload("res://scripts/duel/pairs/portal_transit.gd")
const Posture := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const UP := Vector3.UP


static func allowed(c: Node, f: Fighter, own: bool) -> bool:
	if not c.home.can_hit(f) or Posture.low(f) or c.lifted.has(f.get_instance_id()):
		return false
	if not own:
		return Transit.allowed(c, f) and c.can_claim(f)
	return not c.retired and f == c.source and not f is Creature and not f.has_meta(Transit.OWNER) and not f.has_meta(Transit.DODGE) \
		and f.holding == null and not is_instance_valid(f.grabbed_by) and f.state == "stand" and not f.in_air() \
		and f.jump_t <= 0.0 and "step" not in RuneTrap.takes(f) and not Knockback.guarded(f) and not DuelDodge.passing(f)


static func clearance(c: Node, g: Dictionary, base: Vector3, speed: float) -> bool:
	if not base.is_finite() or absf(base.y - g.to.y) > 0.23:
		return false
	if c.ev.tip.distance_to(g.exit) > float(Tuning.value("lab.snatch").range_m):
		return false
	var span := Tuning.f("space.drop_height_m") + 0.22
	# Probe a real floor and complete rig envelope through the touchdown
	# and the short skid. The gap itself is never used as a foothold.
	var glide := speed * float(c.cfg.coast_s)
	var steps := maxi(1, ceili(glide / 0.68))
	for i in steps + 1:
		var to: Vector3 = g.to + g.dir * (glide * i / steps)
		if not Path.clear(c, g.f, base, to, span):
			return false
	return true


static func preview(c: Node, f: Fighter, dir: Vector3, own: bool) -> Dictionary:
	if not allowed(c, f, own):
		return {}
	var base: Vector3 = c.ground(f.torso.global_position)
	if not base.is_finite():
		return {}
	var axis := dir.slide(UP).normalized()
	if axis.is_zero_approx():
		return {}
	var at: Vector3 = base + axis * float(c.cfg.step_m if not own else c.cfg.walk_m)
	if not c.sees(f.torso.global_position, at + UP * 0.94):
		return {}
	var to := Path._floor(c, at + axis * Tuning.f("combo.slingshot.exit_m"))
	if not to.is_finite():
		return {}
	var rise := Tuning.f("space.drop_height_m")
	var g := {"f":f, "from":base, "at":at, "dir":axis, "to":to, "exit":to + UP * rise,
		"own":own, "due":float(c.age) + float(c.cfg.warn_s), "until":float(c.age) + (float(c.coat) if own else float(c.cfg.window_s) * Tuning.f("combo.payload_share")),
		"passes":0, "born":c.age, "rim":0.87, "r":0.71}
	if not clearance(c, g, base, 0.0):
		return {}
	return g


static func cross(c: Node, g: Dictionary, base: Vector3, speed: float) -> Dictionary:
	var f: Fighter = g.f
	var rule: Dictionary = Tuning.value("lab.freefall")
	if g.passes != 0 or int(rule.pass_limit) < 1 or c.age < float(g.due) or c.age >= float(g.until) or not allowed(c, f, g.own):
		return {}
	var cap := minf(Tuning.f("combo.max_push"), float(c.home.room.limits().dv_mps))
	var v := clampf(speed * Tuning.f("combo.payload_share"), 0.0, cap)
	if v <= 0.02 or not clearance(c, g, base, v):
		c.note("unsafe", g.to)
		return {}
	if not g.own and (Tuning.i("combo.zone_control_hits") < 1 or not RuneTrap.claim_control(f, float(rule.limit_s))):
		c.note("immune", f)
		return {}
	var at := f.torso.global_position
	var offset := Vector3(g.to.x - at.x, g.exit.y - base.y, g.to.z - at.z)
	var next: Vector3 = g.dir * v + UP * float(c.cfg.lift_mps)
	var dv := next - f.torso.linear_velocity
	var q := {"f":f, "at":g.to, "exit":g.exit, "start":c.age, "speed":0.0, "passes":1, "own":g.own, "dir":g.dir, "carry_mps":v,
		"soft":false, "done":false, "y":at.y + float(g.to.y) - base.y, "cast":c.get_instance_id(), "cfg":rule}
	g.passes = 1
	f.set_meta(Transit.OWNER, q.cast)
	for part: RigidBody3D in Path.limbs(f):
		var spin := part.angular_velocity
		var motion := part.linear_velocity
		part.global_position += offset
		part.linear_velocity = motion + dv
		part.angular_velocity = spin
		part.snap_drawing()
	if not f is Creature:
		for ft in f.feet.values():
			if ft != null:
				for key in ["from", "anchor", "land"]:
					ft[key] += offset
		f.jump_t = maxf(f.jump_t, 0.14)
		f.set_meta(Transit.DODGE, g.dir)
	c.note("self_pass" if g.own else "passed", f)
	c.cue("bubble_out", g.exit)
	return q
