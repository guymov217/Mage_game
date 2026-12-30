extends "res://scripts/duel/pairs/pair_forms.gd"
## Air first. The front is physical, the leaf is the victim's own rig.
## Drive persists only while the path is open. Nothing changes gravity
## settings or attaches a joint, so an expired cast needs no repair.
const Wind := preload("res://scripts/duel/pairs/gale.gd")
const Art := preload("res://scripts/duel/pairs/tumble_art.gd")
var wind: Wind
var vanes := []
var rides := []
var ribbons := []
var _next := 0.0
var _glide := false


func start() -> void:
	wind = Wind.new(self, float(cfg.front_mps))
	wind.on_body = _sweep
	super()


func release_look() -> Dictionary:
	return {"chunks":[Art.LEAF, Art.LILAC], "sparks":[Art.MINT, Art.WHITE], "light":Art.MINT, "n":16}


func busy() -> bool:
	return not wind.gusts.is_empty() or not vanes.is_empty() or not rides.is_empty() or not ribbons.is_empty() or _glide


func _gust(a: Vector3, d: Vector3, half: float, reach: float) -> void:
	var g := wind.blow(a, d, half, reach, float(cfg.front_s))
	g.aimed = true
	g.used = false
	cue("snow_wind", a)


func bolt() -> void:
	_gust(ev.tip, ev.aim_dir, float(cfg.half_deg), float(cfg.range_m))


func burst() -> void:
	_gust(source.torso.global_position, flat_aim(), 180.0, float(cfg.burst_m))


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
	set_coat(_shed)
	_glide = true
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
		dir = (dir + dir.cross(UP) * 0.77).normalized()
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
	var span := Tuning.f("levitation.hang_s") * Tuning.f("combo.payload_share") * float(home.room.dazes(f))
	if self.get_meta(&"rolled_receipt","")=="chaos+levitation":
		span *= preload("res://scripts/duel/pairs/wing_weight.gd").factor(self,f)
		if span<=0.0:
			return
	if own:
		span = minf(span, float(cfg.glide_s))
	if span < 0.04 or (not f is Creature and f.state != "stand") or not RuneTrap.claim_control(f, span):
		return
	var centre := Knockback.com(f)
	if not own and not f is Creature:
		f.fall(span)
		if f.state != "down":
			return
	elif f is Creature:
		f.stagger = maxf(f.stagger, span)
	var turn := deg_to_rad(float(cfg.turn_deg)) * curve
	if spec.form == "burst":
		turn *= 1.29
	if own:
		turn *= 0.58
	var top := Tuning.f("combo.air_levitation.carry_height_m")
	var origin := ground(centre)
	var height := top - 0.18
	if origin.is_finite():
		height = clampf(centre.y - origin.y + 0.24, 0.35, top - 0.08)
	var q := {"f":f, "own":own, "dir":dir, "turn":turn, "born":age, "ends":age + span, "span":span,
		"start":centre, "at":centre, "height":height, "m":0.0, "factor":factor, "sample":age,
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
				p.apply_central_impulse(-flat.limit_length(float(cfg.carry_mps) + 0.54) * p.mass)
	if why == "slap":
		cue("impact_earth", q.at)
		splash(q.at, UP, 14, 2.25, 0.054, [Art.WHITE, Art.LEAF], 0.67)
	# Early counters end the spell's contribution to the fall. Do not
	# lengthen a shorter recovery or cancel a more recent longer injury.
	if not q.own and not f is Creature and f.state == "down" and f.down_timer <= q.ends - age + 0.05:
		f.down_timer = minf(f.down_timer, 0.17)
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
	var left := Tuning.f("levitation.max_drift_m") - float(q.m)
	if left <= 0.025:
		_end(q, "limit")
		return
	if age >= q.ends:
		_end(q, "land")
		return
	var u := clampf((age - q.born) / q.span, 0.0, 1.0)
	var dir: Vector3 = q.dir.rotated(UP, -q.turn * u)
	q.axis = UP.cross(dir)
	var floor_ := ground(at, 2.5)
	if not floor_.is_finite() or at.y - floor_.y > Tuning.f("combo.air_levitation.carry_height_m") + 0.13:
		_end(q, "ledge")
		return
	if _blocked(at, dir) or _blocked(floor_ + UP * 0.29, dir):
		_end(q, "slap")
		return
	var factor := float(q.factor)
	var speed := minf(float(cfg.glide_mps if q.own else cfg.carry_mps), float(home.room.limits().dv_mps))
	var now := Knockback.com_velocity(f)
	var goal := dir * minf(speed * factor, left * 7.5)
	var y := clampf((floor_.y + float(q.height) - at.y) * 7.0, -1.52, 1.3)
	if not sees(at, at + UP * float(cfg.roof_m)):
		y = minf(-0.25, y)
	var change := (goal + UP * y - now).limit_length(float(cfg.accel_mps2) * factor * dt)
	if q.own:
		f.jump_t = maxf(f.jump_t, dt * 3.0)
	var spin := 0.0 if q.own or f is Creature else float(cfg.spin_rad_s)
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or p.freeze:
			continue
		var orbital: Vector3 = (q.axis as Vector3).cross(p.global_position - at) * spin
		var drift := (orbital - (p.linear_velocity - now)).limit_length(14.0 * dt) if spin > 0.0 else Vector3.ZERO
		var gravity := UP * f.gravity * p.gravity_scale * dt * factor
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
			_touch(f, p.global_position, d.cross(UP) if rotor else flat_aim(), 0.87)


func work(dt: float) -> void:
	ribbons = ribbons.filter(func(q): return age - q.born < float(cfg.after_s))
	if retired or not home.live():
		rides.clear()
		wind.gusts.clear()
		vanes.clear()
		_glide = false
		held = -1.0
		return
	if age > spec.duration_s:
		vanes.clear()
	if _glide:
		_glide = false
		_begin(source, flat_aim(), 1.0, true)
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
