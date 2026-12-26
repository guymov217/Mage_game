extends "res://scripts/duel/pairs/pair_forms.gd"
## Levitation then Air. There is one shared view of the air itself. No
## camera overlay, blindness immunity, new control state or private sight.
const Art := preload("res://scripts/duel/pairs/clean_air_art.gd")
const Air := preload("res://scripts/duel/pairs/clean_air_window.gd")
var pockets := []
var pops := []
var ray := {}
var _fanned := {}
var _fog_at := 0.0
var _breath_end := INF
var _damp_rune := false


func release_look() -> Dictionary:
	return {"chunks":[Art.SHELL, Art.RIM], "sparks":[Art.MINT, Art.WHITE], "light":Art.SHELL, "n":14}


func busy() -> bool:
	return not pockets.is_empty() or not pops.is_empty()


func _put(at: Vector3, mode: String, dir: Vector3, width: float, reach := 0.0) -> Dictionary:
	lasting = true
	var q := {"at":at, "start":at, "mode":mode, "dir":dir, "reach":reach, "r":width,
		"ends":age + Tuning.f("levitation.hang_s"), "damp":false, "held":false,
		"arm":age, "vy":0.0, "n":pockets.size(), "self_clear":false}
	if mode == "sail":
		q.ends += reach / float(cfg.bolt_mps)
	pockets.append(q)
	return q


func bolt() -> void:
	_put(ev.tip, "sail", ev.aim_dir.normalized(), float(cfg.contact_m), float(cfg.range_m))
	cue("bubble_out", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_put(ev.tip, "sail", ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.fan_deg) * i)), float(cfg.contact_m), float(cfg.burst_m))
	cue("bubble_out", ev.tip)


func beam() -> void:
	super()
	_put(ev.tip, "tow", ev.aim_dir, float(cfg.contact_m))
	cue("bubble_out", ev.tip)


func nova() -> void:
	_put(source.torso.global_position, "halo", flat_aim(), float(cfg.nova_m))
	cue("bubble_out", source.torso.global_position)


func wall() -> void:
	var row_ := row(int(cfg.wall_n), float(cfg.wall_half_m))
	for p: Vector3 in row_:
		var q := _put(p + UP * float(cfg.eye_m), "park", flat_aim(), float(cfg.gate_m))
		q.arm = age + float(cfg.arm_s)
	if not row_.is_empty():
		cue("bubble_out", row_[row_.size() >> 1])


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		_put(base + UP * float(cfg.eye_m), "side", flat_aim(), float(cfg.rod_m))
		cue("bubble_out", base)


func rune() -> void:
	var base := spot_ahead()
	if base.is_finite():
		set_trap(base, float(cfg.rune_m))
		cue("rune_carve", base)


func imbue() -> void:
	set_coat(_shed)
	cue("bubble_out", source.torso.global_position)


func _shed(_h: HitEvent, p: VoxelPart) -> void:
	if is_instance_valid(p):
		splash(p.global_position, UP, 12, 2.67, 0.035, [Art.MINT, Art.SHELL], 0.68)
	coat = 0.0
	note("shed")


func _park(q: Dictionary) -> void:
	q.mode = "park"
	q.ends = age + Tuning.f("levitation.hang_s")
	note("parked", q.at)
	cue("orb_seat", q.at)


func _opens(q: Dictionary) -> bool:
	var hand: Caster = home.room.hand(ev.slot)
	if not is_instance_valid(hand) or hand.input == null:
		return false
	if hand.input.fire_held and hand.input.fire_hand == ev.hand:
		if age >= float(cfg.charge_s):
			q.held = true
		return false
	return bool(q.held)


func _move(q: Dictionary, dt: float) -> void:
	var a: Vector3 = q.at
	var dst := a
	match q.mode:
		"sail":
			var reach := float(q.reach) - a.distance_to(q.start)
			if _opens(q) or reach <= 0.001:
				_park(q)
				return
			dst = a + q.dir * minf(reach, dt * float(cfg.bolt_mps))
		"tow":
			if ray.is_empty():
				_park(q)
				return
			dst = a.move_toward(ray.to, float(cfg.beam_mps) * dt)
			q.dir = ray.dir
			q.ends = age + Tuning.f("levitation.hang_s")
		"side":
			if not is_instance_valid(source) or not source.alive or not is_instance_valid(source.torso):
				_park(q)
				return
			if age < float(cfg.free_s):
				return
			var goal := source.torso.global_position + UP * 0.47 - flat_aim().cross(UP) * 0.63
			q.r = float(cfg.gate_m)
			dst = a.move_toward(goal, float(cfg.side_mps) * dt)
		"fall":
			q.vy -= 14.0 * dt
			dst = a + UP * (float(q.vy) * dt)
		_:
			return
	if dst.is_equal_approx(a):
		return
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, dst, MASK))
	if hit.is_empty():
		q.at = dst
		return
	q.at = hit.position + hit.normal * 0.044
	if q.mode == "fall":
		note("floor", q.at)
		_burst_look(q, false)
		return
	if q.mode == "tow":
		held = -1.0
		ray.clear()
	_park(q)


func _burst_look(q: Dictionary, gust: bool) -> void:
	pockets.erase(q)
	pops.append({"at":q.at, "born":age, "dir":q.dir, "r":_radius(q) if gust else 0.34, "damp":q.damp})
	splash(q.at, UP, 18 if gust else 6, 3.02, 0.047, [Art.SHELL, Art.MINT, Art.WHITE], 0.72)
	cue("bubble_pop", q.at)
	if q.mode == "tow":
		ray.clear()
		held = -1.0


func _radius(q: Dictionary) -> float:
	var push := absf(float(Grammar.element("air").get("push", 0.0)))
	var radius := float(cfg.blast_m) * (1.0 + push * Tuning.f("spell.payload_push_blast"))
	return radius * (0.58 if q.damp else 1.0)


func _away(at: Vector3, pos: Vector3, fallback: Vector3) -> Vector3:
	var d := (pos - at).slide(UP)
	if d.length() < 0.12:
		d = fallback.slide(UP)
	if d.length() < 0.01:
		d = flat_aim()
	return (d.normalized() + UP * 0.19).normalized()


func _gust(q: Dictionary, f: Fighter, d: Vector3, distance: float, direct: bool) -> void:
	var id := f.get_instance_id()
	if _fanned.has(id) or not home.can_hit(f) or DuelDodge.passing(f) or (not f is Creature and f != source and friend(f)):
		return
	if f != source and warded(f, d, f.torso.global_position, "air"):
		return
	var power := budget * Tuning.f("combo.payload_share")
	var force := Knockback.blast_P(power, Knockback.school_k("air"), distance, _radius(q))
	var dv := force / maxf(1.0, Knockback.body_mass(f))
	if direct:
		dv = maxf(dv, 1.61 * clampf(sqrt(spec.power), 0.74, 1.13))
	dv = minf(float(cfg.blast_mps), dv) * (float(cfg.earth_k) if q.damp else 1.0)
	if dv > 0.01:
		_fanned[id] = true
		pay_off(f, d, dv / Tuning.f("knockback.gain_hit"), Art.print_of(), "air")
		told["pop_speed"] = maxf(dv, float(told.get("pop_speed", 0.0)))


func _puncture(q: Dictionary, f: Fighter, part: VoxelPart) -> void:
	var base: Vector3 = q.at
	var pos := part.global_position
	var d := _away(base, pos, q.dir)
	if f != source and warded(f, d, pos, "levitation"):
		_burst_look(q, false)
		return
	if not struck.has(f.get_instance_id()):
		# Only the membrane can remove matter. Its air never carries a
		# HitEvent to a bystander, a second limb or a neighbouring orb.
		var j := maxf(Tuning.f("combo.min_body_impact"), budget * float(cfg.thump_k))
		var h := blow(f, part, pos, d, j, "levitation")
		if h == null:
			return
		h.set_meta(&"school_trial", true)
		h.set_meta(&"bone_safe", true)
		eats(h, float(cfg.pit_m))
		note("seal", pos)
	_gust(q, f, d, 0.0, true)
	for item: Array in near(base, _radius(q)):
		var other: Fighter = item[0]
		if other != f:
			var p: VoxelPart = item[2]
			_gust(q, other, _away(base, p.global_position, q.dir), float(item[1]), false)
	_burst_look(q, true)
	note("pop", base)


func _touch(q: Dictionary) -> void:
	if age < q.arm or q.mode == "fall":
		return
	var at: Vector3 = q.at
	var radius := float(q.r)
	if q.mode == "halo":
		radius *= clampf(age / float(cfg.free_s), 0.12, 1.0)
	var allow_own: bool = q.mode == "park" and spec.form in ["bolt", "burst", "wall", "beam"]
	allow_own = allow_own and is_instance_valid(source) and is_instance_valid(source.torso) and source.alive
	if allow_own and source.torso.global_position.distance_to(at) > radius + 0.68:
		q.self_clear = true
	for item: Array in near(at, radius, allow_own and q.self_clear):
		var f: Fighter = item[0]
		if not home.can_hit(f) or DuelDodge.passing(f) or (not f is Creature and f != source and friend(f)):
			continue
		if q.mode == "sail" and (f.torso.global_position - at).dot(q.dir) < -0.15 and not f is Creature:
			continue
		_puncture(q, f, item[2])
		return


func _windows() -> void:
	if age < _fog_at:
		return
	_fog_at = age + float(cfg.haze_s)
	for q: Dictionary in pockets:
		if q.mode == "fall":
			continue
		var radius := maxf(float(q.r), Tuning.f("combo.clean_air.radius_m"))
		if Air.clear(self, q.at, radius, int(q.n)) > 0 and not told.has("window"):
			note("window", q.at)
	if coat <= 0.0 or age >= _breath_end or not is_instance_valid(source) or not is_instance_valid(source.torso):
		return
	var eye := source.torso.global_position + UP * 0.55
	if Air.clear(self, eye, Tuning.f("combo.clean_air.radius_m")) > 0 and is_inf(_breath_end):
		_breath_end = age + float(cfg.breath_s)
		note("breath", eye)
		cue("snow_wind", eye)


func work(dt: float) -> void:
	pops = pops.filter(func(p): return age - p.born < float(cfg.flash_s))
	if retired or not home.live():
		pockets.clear()
		held = -1.0
		ray.clear()
		coat = 0.0
		return
	if held >= 0.0:
		ray = stream(dt)
	var stepper := sprung(true)
	if stepper != null:
		var base: Vector3 = trap.at + UP * 0.82
		if sees(base, stepper.torso.global_position):
			var q := _put(base, "park", flat_aim(), float(trap.r))
			q.damp = _damp_rune
			trap.clear()
			var p := brushes(stepper, base, 2.0) if stepper is Creature else stepper.torso
			if is_instance_valid(p):
				_puncture(q, stepper, p)
	_windows()
	for q: Dictionary in pockets.duplicate():
		if age >= q.ends:
			_burst_look(q, false)
			continue
		_move(q, dt)
		if q in pockets:
			_touch(q)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school not in ["gravity", "earth"]:
		return
	if not trap.is_empty() and at.distance_to(trap.at) <= r + float(trap.r):
		if school == "earth":
			_damp_rune = true
		else:
			trap.clear()
	if school == "gravity" and coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
	for q: Dictionary in pockets:
		if q.mode == "fall" or at.distance_to(q.at) > r + float(q.r):
			continue
		if school == "gravity":
			q.mode = "fall"
			q.ends = age + 1.48
			held = -1.0
			ray.clear()
			note("weight", q.at)
		else:
			q.damp = true
			note("damp", q.at)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(at, trap.at, float(trap.r)):
		return trap.at
	for q: Dictionary in pockets:
		if q.mode != "fall" and near_flat(at, q.at, float(q.r) + 0.55):
			return q.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)


func glows() -> Array:
	if not pops.is_empty():
		return [{"at":pops[0].at, "c":Art.MINT, "e":1.89, "r":3.65}]
	if not pockets.is_empty():
		return [{"at":pockets[pockets.size() >> 1].at, "c":Art.SHELL, "e":1.41, "r":2.64}]
	return []
