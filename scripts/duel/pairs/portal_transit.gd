extends RefCounted
## Shared single pass for a floor door. No horizontal teleport, pose
## override, collision exceptions or fixed body. After the crossing the
## solver owns the entire fall. The existing airborne dodge pays its cost.
const Path := preload("res://scripts/duel/pairs/open_grave_exit.gd")
const UP := Vector3.UP
const OWNER := &"floor_door_cast"
const DODGE := &"freefall_first"


static func allowed(c: Node, f: Fighter) -> bool:
	if c.retired or not c.home.can_hit(f) or f == c.source or f.has_meta(OWNER) or f.has_meta(DODGE):
		return false
	if DuelDodge.passing(f) or Knockback.guarded(f) or f.holding != null or is_instance_valid(f.grabbed_by) or f.in_air():
		return false
	if f is Creature:
		var a := f as Creature
		return not a.boss and int(a.memory.get("summoner", -1)) != c.source.slot and float(c.home.room.yields(f)) > 0.0 and not a.reactor().guarded()
	return not c.friend(f) and f.state == "stand" and f.jump_t <= 0.0 and "step" not in RuneTrap.takes(f) and not bool(f.mods.get("unstoppable", false))


static func begin(c: Node, f: Fighter, spot: Vector3, span_m: float, frost_seal := {}, destination := Vector3.INF, offset_m := 0.0) -> Dictionary:
	if not spot.is_finite() or not allowed(c, f) or c.flat_gap(f, spot) > span_m:
		return {}
	var h := Tuning.f("space.drop_height_m")
	var rule: Dictionary = Tuning.value("lab.freefall")
	var base: Vector3 = c.ground(f.torso.global_position, h + 1.7)
	var out_at := base
	var shift := Vector3.ZERO
	if destination.is_finite():
		# Routed doors keep the same pass, control lease, ceiling and exit checks.
		if not base.is_finite() or not frost_seal.is_empty() or c.spec.payload != "space" or not c.spec.subject in ["light","blood"]:
			return {}
		if destination.distance_to(base) > Tuning.f("space.max_range") or absf(destination.y - base.y) > 0.22:
			return {}
		if offset_m > 0.0:
			h = minf(h,offset_m)
		out_at = destination
		shift = out_at - base
	if not base.is_finite() or absf(base.y - spot.y) > 0.3 or not c.sees(spot + UP * 0.17, base + UP * 0.17) or not Path.clear(c, f, base, out_at, h):
		c.note("obstructed", f)
		return {}
	# A frozen door leases the hold and ensuing fall as one contact.
	var prepaid := false
	if not frost_seal.is_empty() and c.spec.subject == "time" and c.spec.payload == "space":
		if not c.has_method(&"consume_clock_seal") or not c.consume_clock_seal(f, frost_seal):
			return {}
		prepaid = true
	elif not frost_seal.is_empty():
		if c.spec.subject != "ice" or c.spec.payload != "space" or not c.has_method(&"consume_frost_seal") or not c.consume_frost_seal(f, frost_seal):
			return {}
		prepaid = true
	if int(rule.pass_limit) < 1 or Tuning.i("combo.zone_control_hits") < 1 or (not prepaid and not RuneTrap.claim_control(f, float(rule.limit_s))):
		c.note("immune", f)
		return {}
	var q := {"f":f, "at":out_at, "exit":out_at + UP * h, "start":c.age, "speed":float(rule.drop_mps), "passes":1,
		"soft":false, "done":false, "y":f.torso.global_position.y + shift.y, "cast":c.get_instance_id(), "cfg":rule}
	var v := f.torso.linear_velocity
	var change := v.slide(UP).limit_length(0.83) - UP * float(q.speed) - v
	f.set_meta(OWNER, q.cast)
	for part: RigidBody3D in Path.limbs(f):
		var speed := part.linear_velocity
		var spin := part.angular_velocity
		part.global_position += shift + UP * h
		part.linear_velocity = speed + change
		part.angular_velocity = spin
		part.snap_drawing()
	if not f is Creature:
		if not shift.is_zero_approx():
			for ft: Variant in f.feet.values():
				if ft != null:
					for key: String in ["from","anchor","land"]:
						ft[key] += shift
		f.jump_t = maxf(f.jump_t, 0.11)
		f.set_meta(DODGE, c.flat_aim())
	c.cue("bubble_out", q.exit)
	c.note("passed", f)
	return q


static func _brake(f: Fighter, cap: float) -> void:
	var dv := maxf(0.0, -cap - f.torso.linear_velocity.y)
	if dv > 0.0:
		for part: RigidBody3D in Path.limbs(f):
			part.linear_velocity += UP * dv


static func end(c: Node, q: Dictionary) -> void:
	if q.is_empty() or q.done or q.cast != c.get_instance_id():
		return
	q.done = true
	if not is_instance_valid(q.f) or q.f.get_meta(OWNER, 0) != q.cast:
		return
	var f: Fighter = q.f
	f.remove_meta(OWNER)
	if not f is Creature and f.has_meta(DODGE):
		f.remove_meta(DODGE)
	if f.alive and is_instance_valid(f.torso):
		_brake(f, float(q.cfg.drop_mps))
		if not f is Creature:
			f.prev_vy = 0.0


static func step(c: Node, q: Dictionary, dt: float) -> String:
	if q.is_empty() or q.done or q.cast != c.get_instance_id():
		return "released"
	if c.retired or not is_instance_valid(q.f) or q.f.get_meta(OWNER, 0) != q.cast or not c.home.can_hit(q.f):
		end(c, q)
		return "released"
	var f: Fighter = q.f
	if DuelDodge.passing(f) or is_instance_valid(f.grabbed_by) or f.holding != null or (not f is Creature and f.state != "stand"):
		c.note("escaped", f)
		end(c, q)
		return "released"
	var delta := f.torso.global_position.y - float(q.y)
	var cap := minf(7.6, float(q.cfg.cap_mps)) * (float(q.cfg.soft_k) if q.soft else 1.0)
	_brake(f, cap)
	q.speed = minf(cap, maxf(float(q.speed), -f.torso.linear_velocity.y))
	if delta > 0.19 and c.age - float(q.start) < float(q.cfg.limit_s):
		if f is Creature:
			var body := (f as Creature).reactor()
			body.reel_t = maxf(body.reel_t, dt * 2.0)
		else:
			f.jump_t = maxf(f.jump_t, dt * 3.0)
		return ""
	var spot: Vector3 = c.ground(f.torso.global_position, Tuning.f("space.drop_height_m") + 1.75)
	end(c, q)
	if not spot.is_finite() or absf(spot.y - q.at.y) > 0.25 or absf(delta) > 0.36 or not Path._stand(c, spot):
		return "released"
	q["foot"] = spot
	return "landed"


static func fall_J(c: Node, q: Dictionary, k: float) -> float:
	if q.is_empty() or not q.has("foot") or not is_instance_valid(q.f) or q.cast != c.get_instance_id():
		return 0.0
	var weight := Knockback.body_mass(q.f) * float(q.speed) * Tuning.f("combo.payload_share") * float(q.cfg.fall_share)
	return minf(float(c.budget) * clampf(k, 0.0, 1.0), weight)
