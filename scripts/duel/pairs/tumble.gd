extends "res://scripts/duel/pairs/pair_forms.gd"
## THE LEAF. Air first: the front is a real blow. Then he has no weight and the wind takes him off his feet, up over whatever low
## thing he hid behind, along a curve, knees drawn in, heels over head twice, and puts him down on his seat behind it.
## The leaf is the victim's own rig, driven only while the path is open: nothing changes gravity settings or attaches a joint, so
## an expired cast needs no repair. How far, how long, how high and how many turns is one row of data for each ending.
const Push := preload("res://scripts/duel/pairs/true_push.gd")
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Art := preload("res://scripts/duel/pairs/tumble_art.gd")
var wind: Wind
var vanes := []
var rides := []
var ribbons := []
var _next := 0.0


func start() -> void:
	wind = Wind.new(self, float(cfg.front_mps))
	wind.on_body = _sweep
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.LEAF, Art.LILAC], "sparks":[Art.MINT, Art.WHITE], "light":Art.MINT, "n":16}


func busy() -> bool:
	return not wind.gusts.is_empty() or not vanes.is_empty() or not rides.is_empty() or not ribbons.is_empty()


func _gust(a: Vector3, d: Vector3, half: float, reach: float) -> void:
	var g := wind.blow(a, d, half, reach, float(cfg.front_s))
	g.aimed = true
	g.used = false
	cue("snow_wind", a)


func bolt() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.half_deg), float(cfg.range_m))


func burst() -> void:
	_gust(source.torso.global_position, flat_aim(), float(cfg.fan_deg), float(cfg.burst_m))


func nova() -> void:
	_gust(source.torso.global_position, flat_aim(), 180.0, float(cfg.nova_m))


func wall() -> void:
	vanes = row(int(cfg.wall_n), float(cfg.wall_half_m))
	_stand()


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		vanes.append(base)
		_stand()


func _stand() -> void:
	if not vanes.is_empty():
		lasting = true
		_next = float(cfg.arm_s)
		cue("snow_wind", vanes[vanes.size() / 2])


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	lasting = true
	set_coat(_shed)
	cue("snow_wind", ev.tip)


func _shed(_h: HitEvent, _part: VoxelPart) -> void:
	coat = 0.0
	for q: Dictionary in rides.duplicate():
		if q.own:
			_end(q, "broken")
	note("shed")


func _sweep(f: Fighter, way: Vector3, k: float, _dt: float, g: Dictionary) -> void:
	if g.used or struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
		return
	var at := skin_at(f, g.from)
	if not g.ring and g.from.direction_to(at).angle_to(g.dir) > float(g.half):
		var found := false
		for pos: Vector3 in meets_at(f, g.from, g.dir, g.far):
			if g.from.direction_to(pos).angle_to(g.dir) <= float(g.half) and sees(g.from, pos):
				at = pos
				found = true
				break
		if not found:
			return
	if not sees(g.from, at):
		return
	var dir := way.slide(UP).normalized()
	if dir.is_zero_approx():
		dir = flat_aim()
	if spec.form == "burst":
		dir = (dir + flat_aim().cross(UP) * 0.5 * signf((at - source.torso.global_position).dot(flat_aim().cross(UP)))).normalized()
	if _touch(f, at, dir, k) and spec.form == "bolt":
		g.used = true


func _touch(f: Fighter, at: Vector3, dir: Vector3, k: float) -> bool:
	if f == source or not home.can_hit(f) or DuelDodge.passing(f) or struck.has(f.get_instance_id()) or (not f is Creature and friend(f)):
		return false
	var part := brushes(f, at, 0.28) if f is Creature else f.torso
	if not is_instance_valid(part) or part.missing or part.severed or warded(f, dir, at, "air"):
		return false
	var h := blow(f, part, at, dir, budget * float(cfg.hit_k) * k, "air")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * sqrt(k))
	var curve := -1.0 if (at - ev.tip).dot(flat_aim().cross(UP)) < -0.14 else 1.0
	if spec.form in ["nova","burst"]:
		curve = 1.0
	_begin(f, dir, curve, false)
	var speed := float(cfg.recoil_mps) * clampf(sqrt(spec.power * k), 0.72, 1.15)
	pay_off(f, dir + UP * 0.13, speed / maxf(0.1, Tuning.f("knockback.gain_hit")), Art.print_of(), "air")
	splash(at, dir, 9, 2.7, 0.063, [Art.WHITE, Art.LEAF], 0.69)
	note("pressure", at)
	return true


func _begin(f: Fighter, dir: Vector3, curve: float, own: bool) -> void:
	var factor := float(home.room.yields(f))
	if factor <= 0.0 or Knockback.guarded(f) or is_instance_valid(f.grabbed_by):
		return
	var plan: Array = cfg.flights["own" if own else spec.form]       # metres, seconds, height of his middle, turns
	var span := float(plan[1]) * float(home.room.dazes(f))
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		span *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if span<=0.0:
			return
	if span < 0.04 or (not f is Creature and f.state != "stand") or (not own and not RuneTrap.claim_control(f, span)):
		return
	var centre := Knockback.com(f)
	if not own and not f is Creature:
		f.fall(span + float(cfg.seat_s))
		if f.state != "down":
			return
	elif f is Creature:
		f.stagger = maxf(f.stagger, span)
	var turn := deg_to_rad(float(cfg.turn_deg)) * curve
	if spec.form == "burst":
		turn *= 1.29
	if own:
		turn *= 0.58
	var origin := ground(centre)
	var low := clampf(centre.y - origin.y, 0.35, 1.3) if origin.is_finite() else 1.0
	var high := minf(float(plan[2]), Tuning.f("combo.air_levitation.carry_height_m"))
	var q := {"f":f, "own":own, "dir":dir, "turn":turn, "born":age, "ends":age + span, "span":span,
		"start":centre, "at":centre, "low":low, "high":high, "floor":origin.y if origin.is_finite() else centre.y - 1.0, "far":float(plan[0]), "turns":float(plan[3]),
		"seat":-1.0, "look":Push.look(self, f), "turned":0.0, "m":0.0, "factor":factor, "sample":age,
		"path":[centre], "axis":UP.cross(dir), "spin":0.0}
	rides.append(q)
	if not own and not f is Creature:
		# Off-centre entry pressure. Equal and opposite impulses spin
		# the leaf without paying for a second translation of its body.
		var ankle := leg(f)
		if is_instance_valid(ankle) and not ankle.freeze:
			var couple := dir * minf(ankle.mass, f.torso.mass) * 1.75
			ankle.apply_central_impulse(-couple)
			f.torso.apply_central_impulse(couple)
	note("glide" if own else "leaf", f)
	cue("snow_wind", centre)


## The curve is flown: he comes down on his seat, legs out in front of him, and sits there a moment. One who turned his look
## against the spin all the way comes down on his feet.
func _sit(q: Dictionary) -> void:
	var f := q.f as Fighter
	var feet := float(q.turned) * signf(float(q.turn)) >= deg_to_rad(float(cfg.feet_deg))
	if q.own or f is Creature or feet:
		if feet and f.state == "down":
			f.down_timer = minf(f.down_timer, 0.02)
			note("on_feet", f.get_instance_id())
		_end(q, "land")
		return
	q.seat = age
	f.down_timer = maxf(f.down_timer, float(cfg.seat_s))
	note("seat", f.get_instance_id())


## His own limbs in the roll: knees to the chest; on his seat the legs lie out in front. Extra velocity of one part, m/s.
func _pose(f: Fighter, p: VoxelPart, seated: bool) -> Vector3:
	var x := -0.11 if String(p.part_name).ends_with("L") else 0.11
	var want := Vector3.INF
	if String(p.part_name).begins_with("shin"):
		want = Vector3(x, -0.3, 0.72) if seated else Vector3(x, -0.42, 0.36)
	elif String(p.part_name).begins_with("thigh"):
		want = Vector3(x, -0.3, 0.32) if seated else Vector3(x, -0.24, 0.3)
	if not want.is_finite():
		return Vector3.ZERO
	return ((f.torso.global_transform * (want * f.S)) - p.global_position).limit_length(0.5) * float(cfg.pose_k)


func _end(q: Dictionary, why: String) -> void:
	rides.erase(q)
	ribbons.append({"path":q.path, "born":age, "axis":q.axis})
	var f := q.f as Fighter
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso):
		return
	if why in ["slap", "limit", "earth"]:
		# Remove the incoming horizontal motion once. No spring and no
		# pushing a body up against a wall after it first touches.
		var flat := Knockback.com_velocity(f).slide(UP)
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(-flat.limit_length(float(q.far) / maxf(0.1, float(q.span)) + 0.54) * p.mass)
	if why == "slap":
		cue("impact_earth", q.at)
		splash(q.at, UP, 14, 2.25, 0.054, [Art.WHITE, Art.LEAF], 0.67)
	# Early counters end the spell's contribution to the fall. Do not
	# lengthen a shorter recovery or cancel a more recent longer injury.
	if not q.own and not f is Creature and f.state == "down" and f.down_timer <= q.ends - age + 0.05:
		f.down_timer = minf(f.down_timer, float(cfg.seat_s) if why == "slap" else 0.17)
	if why in ["land", "seated"]:
		cue("impact_floor", q.at)
		var foot := ground(q.at)
		if foot.is_finite():
			splash(foot, UP, 16, 1.9, 0.075, Art.DUST, 0.0)
	note(why, q.at)
	note("dropped", q.m)


func _blocked(at: Vector3, dir: Vector3) -> bool:
	var space := get_world_3d().direct_space_state
	var edge := dir.cross(UP) * 0.24
	for side: Vector3 in [Vector3.ZERO, edge, -edge]:
		var p := at + side
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p, p + dir * float(cfg.brake_m), MASK)).is_empty():
			return true
	return false


func _carry(q: Dictionary, dt: float) -> void:
	var f := q.f as Fighter
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or (not q.own and not home.can_hit(f)) or is_instance_valid(f.grabbed_by) or (not q.own and not f is Creature and f.state != "down"):
		_end(q, "free")
		return
	var at := Knockback.com(f)
	q.m += (at - (q.at as Vector3)).slide(UP).length()
	q.at = at
	var look := Push.look(self, f)
	if not look.is_zero_approx():
		q.turned = float(q.turned) + (q.look as Vector3).signed_angle_to(look, UP)
		q.look = look
	var seated: bool = float(q.seat) >= 0.0
	if seated and age - float(q.seat) >= float(cfg.seat_s):
		_end(q, "seated")
		return
	var left := float(q.far) - float(q.m)
	if not seated and (left <= 0.03 or age >= q.ends):
		_sit(q)
		return
	var u := clampf((age - q.born) / q.span, 0.0, 1.0)
	var dir: Vector3 = q.dir.rotated(UP, -q.turn * u)
	if spec.form == "beam" and held >= 0.0 and not q.own:
		# The held wind goes on carrying him: round the corner, wherever it is pointed.
		var to: Vector3 = ((ev.aim_fn.call() if ev.aim_fn.is_valid() else ev.lock_point) as Vector3 - at).slide(UP)
		if to.length() > 0.6:
			q.dir = (q.dir as Vector3).slerp(to.normalized(), minf(1.0, 2.6 * dt)).normalized() if (q.dir as Vector3).angle_to(to) < 2.9 else q.dir
			dir = q.dir
	q.axis = UP.cross(dir)
	# (whatever is under him: a cup on a table has no flat top, and is no pit)
	var under := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + UP * 0.25, at - UP * 2.8, MASK))
	var floor_: Vector3 = under.get("position", Vector3.INF)
	if not floor_.is_finite() or floor_.y < float(q.floor) - 1.0:
		_end(q, "ledge")
		return
	var factor := float(q.factor)
	var now := Knockback.com_velocity(f)
	var goal := Vector3.ZERO
	var y := -4.0
	# What was asked is what he gets: no row of tall things lifts him from one top to the next.
	var ceiling_ := maxf(float(q.floor) + float(q.high) + float(cfg.over_m), floor_.y + float(cfg.seat_m))
	if not seated:
		# Low things are flown over, tall ones stop him flat.
		if _blocked(at + UP * 0.42, dir) and _blocked(at, dir):
			_end(q, "slap")
			return
		goal = dir * Push.speed(self, f, float(q.far) / float(q.span) * 1.06)
		var high := lerpf(float(q.low), float(q.high), smoothstep(0.0, 0.3, u))
		if u > 0.62:
			high = lerpf(float(q.high), float(cfg.seat_m), smoothstep(0.62, 1.0, u))
		if _blocked(at - UP * 0.35, dir):
			if at.y >= ceiling_ - 0.06:
				_end(q, "slap")
				return
			goal *= 0.35                # (over the edge of it first)
			high = maxf(high, at.y - floor_.y + 0.5)
		y = clampf((minf(floor_.y + high, ceiling_) - at.y) * 9.0, -4.6, 4.2)
		if not sees(at, at + UP * float(cfg.roof_m)):
			y = minf(-0.25, y)
	var change := ((goal + UP * y - now) if not seated else (goal - now).slide(UP)).limit_length(float(cfg.accel_mps2) * factor * dt)
	if q.own:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	var rolls: bool = not q.own and not f is Creature
	var spin := 0.0
	if rolls:
		# Where his head should point now, against where it does: whole turns, then upright on his seat, leaning back.
		var up := f.torso.global_basis.y
		var is_ := atan2(up.dot(dir), up.y)
		var turn_u := clampf((u - 0.03) / 0.93, 0.0, 1.0)
		var must := TAU * float(q.turns) * turn_u if not seated else -float(cfg.lean_rad)
		var rate := TAU * float(q.turns) / (float(q.span) * 0.93) if not seated and turn_u > 0.0 and turn_u < 1.0 else 0.0
		spin = clampf(rate + wrapf(must - is_, -PI, PI) * 7.0, -4.0, float(cfg.spin_rad_s))
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			continue
		var drift := Vector3.ZERO
		if rolls:
			var orbital: Vector3 = (q.axis as Vector3).cross(p.global_position - at) * spin + _pose(f, p, seated)
			drift = (orbital - (p.linear_velocity - now)).limit_length(float(cfg.whirl_mps2) * dt)
		var gravity := UP * f.gravity * p.gravity_scale * dt * factor if not seated else Vector3.ZERO
		p.apply_central_impulse((change + drift + gravity) * p.mass)
	if age >= q.sample:
		q.path.append(at)
		q.sample = age + 0.043
		q.spin = absf(f.torso.angular_velocity.dot(q.axis))
		told["spin"] = maxf(q.spin, float(told.get("spin", 0.0)))
		told["distance"] = maxf(q.m, float(told.get("distance", 0.0)))


func _gate() -> void:
	var rotor := spec.form == "raise"
	var reach := float(cfg.rod_m if rotor else cfg.gate_m)
	for b: Vector3 in vanes:
		var origin := b + UP * 0.81
		for item: Array in near(origin, reach):
			var f: Fighter = item[0]
			var p: VoxelPart = item[2]
			var d := origin.direction_to(p.global_position).slide(UP).normalized()
			if d.is_zero_approx():
				d = flat_aim()
			var going := f.torso.linear_velocity.slide(UP)
			_touch(f, p.global_position, (going.normalized() if going.length() > 0.8 else d.cross(UP)) if rotor else flat_aim(), 0.87)
		if not rotor:
			continue
		# The turning vent carries its own side too, whoever walks into it, without a blow.
		for w: Wizard in court.wizards:
			if is_instance_valid(w) and is_instance_valid(w.f) and w.f.alive and is_instance_valid(w.f.torso) and friend(w.f) and not struck.has(w.f.get_instance_id()):
				var v := w.f.torso.linear_velocity.slide(UP)
				if v.length() > 1.2 and flat_gap(w.f, b) <= reach:
					struck[w.f.get_instance_id()] = true
					_begin(w.f, v.normalized(), 1.0, true)


func work(dt: float) -> void:
	ribbons = ribbons.filter(func(q): return age - q.born < float(cfg.after_s))
	if retired or not home.live():
		rides.clear()
		wind.gusts.clear()
		vanes.clear()
		held = -1.0
		return
	if age > float((cfg.stand_s as Dictionary).get(spec.form, spec.duration_s)):
		vanes.clear()
	if coat > 0.0:
		var dash := DuelDodge.of_fighter(source)
		if is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
			var who: Fighter = source.grabbed_by
			coat = 0.0
			note("shed")
			_touch(who, skin_at(who, source.torso.global_position), (skin_at(who, source.torso.global_position) - source.torso.global_position).slide(UP).normalized(), 1.0)
		elif is_instance_valid(dash) and dash.dashing():
			coat = 0.0
			note("dash", source.get_instance_id())
			_begin(source, dash.dash_dir, 0.4, true)
	if held >= 0.0:
		var ray := stream(dt)
		if not ray.is_empty() and age >= _next:
			_next = age + float(cfg.beam_step_s)
			_gust(ray.from, ray.dir, float(cfg.beam_deg), float(cfg.beam_m))
	var f := sprung(true)
	if f != null:
		var base: Vector3 = trap.at
		trap.clear()
		var d := base.direction_to(f.torso.global_position).slide(UP)
		var way := (flat_aim() + d * 0.55).normalized()
		if sees(base + UP * 0.08, f.torso.global_position):
			_touch(f, skin_at(f, base), way, 0.93)
	if not vanes.is_empty() and age >= _next:
		_next = age + float(cfg.sample_s)
		_gate()
	wind.step(dt)
	for q: Dictionary in rides.duplicate():
		_carry(q, dt)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school not in ["earth","gravity"]:
		return
	for q: Dictionary in rides.duplicate():
		if at.distance_to(q.at) <= r + 0.58:
			_end(q, school)
	if school == "earth":
		for g: Dictionary in wind.gusts.duplicate():
			if float(wind.at(g, at)[0]) > 0.0 or at.distance_to(g.from) <= r:
				wind.gusts.erase(g)
				note("blocked_front", at)
		vanes = vanes.filter(func(b): return at.distance_to(Geometry3D.get_closest_point_to_segment(at, b, b + UP * float(cfg.rotor_m))) > r + 0.17)
		if not trap.is_empty() and trap.at.distance_to(at) <= r + trap.r:
			trap.clear()


func hazard(at: Vector3) -> Vector3:
	for b: Vector3 in vanes:
		if b.distance_to(at) < (float(cfg.rod_m) if spec.form == "raise" else 1.68):
			return b
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not rides.is_empty():
		return [{"at":rides[0].at, "c":Art.LILAC, "e":1.79, "r":2.74}]
	if not vanes.is_empty():
		return [{"at":vanes[vanes.size() / 2] + UP, "c":Art.MINT, "e":1.35, "r":2.93}]
	return []
