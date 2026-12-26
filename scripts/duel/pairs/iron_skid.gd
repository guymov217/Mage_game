extends RefCounted
## Move the original wand, never a second weapon or a disabled input flag.
## The temporary transit state is restored on every exit, including a
## zone retirement or camera/scene change, and only the owner can recall.
const UP := Vector3.UP
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")


static func let_go(c: Node, t: Dictionary) -> Dictionary:
	var f := t.f as Fighter
	if f is Creature or not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return {}
	if not Iron.iron(c, f):
		c.note("wood")
		return {}
	if not is_instance_valid(Matter.current):
		return {}
	var side: String = t.side
	var w: Weapon = f.weapons.get(side)
	if not is_instance_valid(w) or w != t.wand or w.holder != f or f.fixed_hand[side] or w.freeze:
		return {}
	var grip: VoxelPart = f.arm[side].fore
	if not is_instance_valid(grip) or grip.severed or grip.missing or float(Matter.current.read(grip).wet) < float(c.cfg.wet_grip):
		c.note("dry_grip")
		return {}
	var foot: Vector3 = c.ground(w.global_position)
	if not foot.is_finite() or not c.sees(w.global_position, foot + UP * 0.067):
		return {}
	if Knockback.guarded(f) or not RuneTrap.claim_control(f, float(c.cfg.recover_s) + float(c.cfg.return_s)):
		c.note("immune")
		return {}
	var saved := {"layer":w.collision_layer, "mask":w.collision_mask, "cast":c.cast_id}
	if f.release(side) != w:
		return {}
	var start := w.global_transform
	w.freeze = true
	w.collision_layer = 0
	w.collision_mask = 0
	w.linear_velocity = Vector3.ZERO
	w.angular_velocity = Vector3.ZERO
	var toward: Vector3 = (t.goal - foot).slide(UP)
	var dir := toward.normalized() if not toward.is_zero_approx() else (t.dir as Vector3)
	var stop := minf(Tuning.f("combo.disarm_max_m"), toward.length())
	c.cue("rain_blown", start.origin)
	c.note("slip", start.origin)
	return {"f":f, "w":w, "side":side, "saved":saved, "at":foot, "origin":foot, "start":start, "dir":dir, "t":0.0,
		"stop":stop, "gone":0.0, "stopped":not c.wet_at(foot), "returning":false, "path":[foot], "slot":t}


static func retrieve(s: Dictionary) -> bool:
	if not is_instance_valid(s.w):
		return true
	var w := s.w as Weapon
	if not w.is_inside_tree():
		return true
	w.collision_layer = s.saved.layer
	w.collision_mask = s.saved.mask
	w.freeze = false
	if is_instance_valid(w.holder) or not is_instance_valid(s.f) or not s.f.is_inside_tree() or not s.f.alive:
		return true
	var f := s.f as Fighter
	var hands := [s.side, "R" if s.side == "L" else "L"]
	for side: String in hands:
		var arm: VoxelPart = f.arm[side].fore
		if not is_instance_valid(arm) or arm.missing or arm.severed or not arm.is_inside_tree():
			continue
		w.set_meta(&"slip_recall", f.get_instance_id())
		var caught := f.pick_up(side, w)
		w.remove_meta(&"slip_recall")
		if caught:
			return true
	return false


static func _stop(c: Node, s: Dictionary) -> void:
	if not s.stopped:
		c.note("clack", s.at)
		c.cue("brand_clang", s.at)
		s.stopped = true


static func move(c: Node, s: Dictionary, dt: float) -> bool:
	if not is_instance_valid(s.w) or not is_instance_valid(s.f) or not s.f.alive or is_instance_valid(s.w.holder):
		retrieve(s)
		return false
	var w := s.w as Weapon
	var f := s.f as Fighter
	s.t += dt
	var u := clampf(float(s.t) / float(c.cfg.fall_s), 0.0, 1.0)
	var floor_at: Vector3 = s.at + UP * 0.058
	var at: Vector3 = s.start.origin.lerp(floor_at, u * u)
	var d: Vector3 = s.dir
	var pose := Basis(d.cross(UP), PI * 0.5)
	var initial: Basis = s.start.basis
	if u >= 1.0:
		var left: float = s.stop - s.gone
		var dest: Vector3 = s.at + d * minf(left, dt * float(c.cfg.slide_mps))
		if not s.stopped:
			if left < 0.002 or not s.slot.live or not c.wet_at(dest) or not c.sees(floor_at, dest + UP * 0.058):
				_stop(c, s)
			else:
				var spot: Vector3 = c.ground(dest + UP * 0.06, 0.34)
				if not spot.is_finite() or absf(spot.y - s.at.y) > 0.11:
					_stop(c, s)
				else:
					s.gone += (spot - (s.at as Vector3)).slide(UP).length()
					s.at = spot
					at = spot + UP * 0.058
					if spot.distance_to(s.path.back()) > 0.09:
						s.path.append(spot)
					c.told["skid_m"] = maxf(float(s.gone), float(c.told.get("skid_m", 0.0)))
		if not s.returning and ((s.stopped and f.torso.global_position.slide(UP).distance_to(at.slide(UP)) < float(c.cfg.pick_m)) or s.t >= c.cfg.recover_s):
			s.returning = true
			s.time_back = s.t
			s.from = at
			_stop(c, s)
		if s.returning:
			var k := clampf((s.t - s.time_back) / float(c.cfg.return_s), 0.0, 1.0)
			if k >= 1.0:
				if retrieve(s):
					c.note("caught", s.gone)
					return false
				return s.t < float(c.cfg.recover_s) + 0.6
			var grip: VoxelPart = f.arm[s.side].fore
			if is_instance_valid(grip) and not grip.severed:
				at = s.from.lerp(grip.global_position, k) + UP * sin(k * PI) * 0.36
	w.global_transform = Transform3D(initial.slerp(pose, u), at)
	return true
