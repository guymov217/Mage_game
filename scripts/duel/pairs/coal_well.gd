extends "res://scripts/duel/pairs/pair_forms.gd"
## Two distinct strikes share a control ledger. A marker cannot pull,
## overlap never stacks, and a freed body cannot be caught by a second core.
const Hearth := preload("res://scripts/duel/pairs/coal_well_art.gd")
const Pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
var marks := []
var wells := []
var jet := {}
var low := false
var timed := {}
var pulls := {}
var burns := {}
var _reply := {}
var _sampled := false
var _scene_at := 0.0
var _next_read := 0.0


func start() -> void:
	low = spec.subject == "gravity"
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": Hearth.COAL, "sparks":[Hearth.GOLD, Hearth.WHITE], "shape":"block", "light": Hearth.AMBER, "n":15}


func ready_for(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or f == source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return not _allied_summon(f)
	return not friend(f)


func _point(at: Vector3, r: float, k: float, wait: float, span := 1.0) -> void:
	if not at.is_finite() or marks.size() + wells.size() >= int(cfg.max_n):
		return
	if low:
		var height := float(cfg.drop_m)
		if not sees(at + UP * 0.08, at + UP * height):
			note("roof")
			return
		wait = Tuning.f("combo.gravity_drop_delay_s")
	var point := {"at": at, "r": r, "k": k, "born": age, "due": age + wait, "span": span,
		"until": age + wait + span * Tuning.f("combo.furnace.pull_s"), "hot": 1.0}
	marks.append(point)
	if marks.size() == 1:
		cue("charge_hum_rise", at)
	note("marker", at)


func wall() -> void:
	for a: Vector3 in row(int(cfg.wall_n), float(cfg.half_m)):
		if sees(ev.tip, a + UP * 0.6):
			_point(a, float(cfg.wall_m), 0.86, float(cfg.arm_s))


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.39):
		_point(a, float(cfg.raise_m), 0.94, float(cfg.arm_s))


func burst() -> void:
	var origin := feet_point()
	var mid := origin + flat_aim() * float(cfg.ring_m)
	for i in [0, -1, 1]:
		var a := ground(mid + flat_aim().cross(UP) * float(i) * float(cfg.fan_m))
		if a.is_finite() and sees(origin + UP * 0.64, a + UP * 0.64):
			_point(a, float(cfg.burst_m), 0.78, 0.12, 0.61)


func nova() -> void:
	if low:
		for at: Vector3 in ring(int(cfg.ring_n), float(cfg.ring_m)):
			_point(at, float(cfg.nova_m), 0.79, 0.0, 0.82)
	else:
		_point(feet_point(), float(cfg.nova_m), 0.89, 0.13)


func beam() -> void:
	super()
	cue("fire_wave" if not low else "prism_ray", ev.tip)


func _beam(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty() or _sampled:
		return
	_sampled = true
	if not low and is_instance_valid(jet.hit.get("fighter")):
		var f: Fighter = jet.hit.fighter
		if not ready_for(f) or warded(f, jet.dir, jet.to, "fire"):
			return
	var point: Vector3 = jet.to if not jet.hit.is_empty() else ev.lock_point
	var floor_at := ground(point - jet.dir * 0.08)
	if floor_at.is_finite():
		_point(floor_at, float(cfg.bolt_m), 0.91, 0.12)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.31):
		set_trap(a, spec.radius_m)
		cue("rune_carve", a)


func _trap() -> void:
	if age < float(trap.arm):
		return
	for f: Fighter in others():
		if not ready_for(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r) or not sees(trap.at + UP * 0.2, f.torso.global_position):
			continue
		if trap.get("waiting", 0) != f.get_instance_id():
			trap["waiting"] = f.get_instance_id()
			return
		_point(trap.at, maxf(float(cfg.bolt_m), float(trap.r)), 0.94, 0.08)
		trap.clear()
		note("sprung", f)
		return
	trap.erase("waiting")


func imbue() -> void:
	set_coat(_burner)
	cue("palm_runes_seal", ev.tip)


func _burner(h: HitEvent, part: VoxelPart) -> void:
	if coat <= 0.0 or retired or h.kind == "burn" or h.momentum() <= 0.0:
		return
	coat = 0.0
	_reply = coat_hit(h, part.global_position if is_instance_valid(part) else source.torso.global_position)
	note("shed", part)


func _answer() -> void:
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if _reply.is_empty():
		return
	var a: Vector3 = _reply.at
	for f: Fighter in others():
		if not ready_for(f) or not coat_from(f, _reply):
			continue
		var p := brushes(f, a, float(cfg.coat_m))
		if is_instance_valid(p) and sees(a, p.global_position):
			var floor_at := ground(p.global_position)
			if floor_at.is_finite():
				_point(floor_at, float(cfg.bolt_m), 0.74, 0.07, 0.73)
		break
	_reply.clear()


func _impact(f: Fighter, part: VoxelPart, at: Vector3, d: Vector3, k: float) -> bool:
	if not ready_for(f) or struck.has(f.get_instance_id()) or not is_instance_valid(part) or part.fighter != f or part.severed or part.missing:
		return false
	if d.is_zero_approx():
		d = flat_aim()
	d = d.normalized()
	# A front Ward stops an incoming fireball. A delayed, vertical
	# gravity strike has no front. Its warning is the painted floor.
	if not low and warded(f, d, at, "fire"):
		return false
	var h := blow(f, part, at, d, budget * float(cfg.hit_k) * k, spec.subject, "blunt" if low else "burn")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power * k), 0.64, 1.0))
	var way := d.slide(UP).normalized()
	if way.is_zero_approx():
		way = flat_aim()
	var speed := float(cfg.push_mps) * sqrt(k) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, way, speed, Hearth.pay(), spec.subject)
	note("landed", part)
	return true


func _open(q: Dictionary) -> void:
	if low and not sees(q.at + UP * 0.1, q.at + UP * float(cfg.drop_m)):
		note("roof")
		return
	var centre: Vector3 = q.at + UP * (0.29 if low else 0.86)
	q["mid"] = centre
	q["end"] = float(q.until)
	wells.append(q)
	for f: Fighter in others():
		if not ready_for(f) or struck.has(f.get_instance_id()):
			continue
		var r := float(q.r)
		var part := brushes(f, centre + UP * 0.71, r + 0.72) if f is Creature else f.torso
		if not is_instance_valid(part) or flat_gap(f, q.at) > r:
			continue
		var at := skin_at(f, centre) if f is Creature else part.global_position
		if absf(at.y - centre.y) > float(cfg.drop_m) or not sees(centre, at):
			continue
		var d := Vector3.DOWN if low else at - centre
		_impact(f, part, at, d, float(q.k))
	home.scar.mark(q.at, minf(float(q.r), 0.78), "char")
	splash(centre, UP, 15, 2.21, 0.067, Hearth.FIRE, 0.63)
	cue("impact_floor" if low else "fire_in", q.at)
	note("well", centre)
	opened(q)


func _permit(f: Fighter) -> bool:
	if Knockback.guarded(f) or f.state in ["down", "rising"] or is_instance_valid(f.grabbed_by):
		return false
	if f is Creature:
		return not (f as Creature).boss and not (f as Creature).reactor().guarded() and float(home.room.yields(f)) > 0.0
	return not low or not f.in_air()


func _claim(f: Fighter, q: Dictionary) -> void:
	var id := f.get_instance_id()
	if timed.has(id) or Tuning.i("combo.zone_control_hits") <= 0:
		return
	timed[id] = 0
	var span := minf(float(q.end) - age, float(cfg.control_s)) * clampf(float(home.room.dazes(f)), 0.0, 1.0)
	if not _permit(f) or span < 0.05 or not RuneTrap.claim_control(f, span):
		return
	timed[id] = 1
	pulls[id] = {"f": f, "end": age + span, "well": q}
	note("caught", f)


func _drop_grip(id: int) -> void:
	if pulls.has(id):
		pulls.erase(id)
		note("released", id)


func _drag(dt: float) -> void:
	for id: int in pulls.keys():
		var s: Dictionary = pulls[id]
		var q: Dictionary = s.well
		if age >= float(s.end) or age >= float(q.end) or not is_instance_valid(s.f):
			_drop_grip(id)
			continue
		var f: Fighter = s.f
		if not ready_for(f) or not _permit(f) or not sees(q.mid, f.torso.global_position):
			_drop_grip(id)
			continue
		var delta: Vector3 = q.mid - f.torso.global_position
		var horizontal := delta.slide(UP)
		if horizontal.length() > float(cfg.radius_m) or absf(delta.y) > 2.15:
			_drop_grip(id)
			continue
		if horizontal.length() <= 0.12:
			continue
		var d := horizontal.normalized()
		var low_stance := Pivot.low(f)
		var k := float(q.hot) if low else (0.5 if low_stance else 1.0)
		var v := f.torso.linear_velocity.slide(UP)
		var v_in := minf(horizontal.length() * 2.45, float(cfg.speed_mps)) * k
		# Preserve every bit of tangential velocity. A sideways step is
		# a genuine exit, not a second fight against an aim-lock.
		if v.dot(d) < v_in:
			var target := v.slide(d) + d * v_in
			carry(f, target, float(cfg.accel) * k, dt)
		if low and not low_stance and not f is Creature and not f.torso.freeze:
			var lean := d * (float(cfg.lean) * dt * k)
			f.torso.apply_impulse(lean * f.torso.mass, UP * 0.14)


func _core(q: Dictionary, f: Fighter, p: VoxelPart) -> void:
	var id := f.get_instance_id()
	if age < float(burns.get(id, -1.0)) or Knockback.guarded(f):
		return
	var heat := float(q.hot) * float(q.k)
	if heat < 0.12:
		return
	var cap := Tuning.f("combo.furnace.burn_dps_cap")
	if cap <= 0.0:
		return
	# Fire.tick removes at most three voxels per spot tick. Supply at
	# most one sub-tick spot per interval, shared by every well and arm.
	burns[id] = age + maxf(Fire.SPOT_EVERY + 0.011, 3.0 / cap)
	var at: Vector3 = p.to_global(p.to_local(q.mid).clamp(-p.half_ext, p.half_ext))
	if f is Creature:
		var j := minf(budget * 0.045 * heat, left_for(f))
		var h := blow(f, p, at, UP, j, "fire", "burn")
		if h == null:
			return
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"school_trial", true)
		eats(h, float(cfg.pit_m) * 0.26)
	else:
		var span := Fire.SPOT_EVERY * clampf(0.95 * heat * SpellHits.damage_scale(ev.slot, f), 0.0, 0.95)
		if span <= 0.0:
			return
		var spot := Fire.add_spot(p, "fire", span, at)
		if spot.is_empty():
			return
	note("singed", p)


func _read() -> void:
	for f: Fighter in others():
		if not ready_for(f):
			continue
		var nearest := INF
		var best := {}
		for q: Dictionary in wells:
			var at: Vector3 = q.mid
			var gap := at.distance_squared_to(f.torso.global_position)
			if gap > 36.0 or gap >= nearest or not sees(at, f.torso.global_position):
				continue
			if (f.torso.global_position - at).slide(UP).length() <= float(cfg.radius_m) and absf(f.torso.global_position.y - at.y) <= 2.15:
				nearest = gap
				best = q
		if not best.is_empty():
			_claim(f, best)
			var p := brushes(f, best.mid, float(cfg.core_m))
			if p != null and sees(best.mid, p.global_position):
				_core(best, f, p)


func opened(_q: Dictionary) -> void: pass
func cooling(_q: Dictionary, _dt: float) -> void: pass
func scene(_q: Dictionary) -> void: pass
func cooled(_q: Dictionary, _natural: bool) -> void: pass


func _close(q: Dictionary, natural: bool) -> void:
	wells.erase(q)
	q.end = age
	for id: int in pulls.keys():
		if pulls[id].well == q:
			_drop_grip(id)
	cooled(q, natural)
	note("cold", q.at)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if held >= 0.0:
		_beam(dt)
	else:
		jet.clear()
	if not trap.is_empty():
		_trap()
	if coat > 0.0 or not _reply.is_empty():
		_answer()
	for q: Dictionary in marks.duplicate():
		if age >= float(q.due):
			marks.erase(q)
			_open(q)
	for q: Dictionary in wells.duplicate():
		if age >= float(q.end):
			_close(q, true)
		else:
			cooling(q, dt)
	if wells.is_empty():
		return
	if age >= _scene_at:
		_scene_at = age + float(cfg.scene_s)
		for q: Dictionary in wells.duplicate():
			scene(q)
	if age >= _next_read:
		_next_read = age + float(cfg.read_s)
		_read()
	_drag(dt)


func _quench(at: Vector3, r: float, light: bool) -> void:
	for q: Dictionary in wells.duplicate():
		if at.distance_to(q.mid) <= r + float(cfg.core_m) and sees(at, q.mid):
			_close(q, false)
			cue("bubble_pop" if light else "steam_hiss", at)
			splash(at, UP, 14, 1.81, 0.054, [Hearth.WHITE, Hearth.SMOKE], 0.5)
			note("broken" if light else "quenched", at)
	if not low:
		for q: Dictionary in marks.duplicate():
			if at.distance_to(q.at) <= r + 0.26:
				marks.erase(q)
				note("broken" if light else "quenched", at)
		if not trap.is_empty() and near_flat(trap.at, at, r):
			trap.clear()
			note("quenched")
		if coat > 0.0 and source.torso.global_position.distance_to(at) < r + 0.38:
			coat = 0.0
			note("shed")


func water(at: Vector3, r: float) -> void:
	if not retired:
		_quench(at, r, false)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired:
		return
	if school == "light" and not low:
		_quench(at, r, true)
	if school == "levitation":
		for f: Fighter in others():
			if ready_for(f) and brushes(f, at, r) != null:
				timed[f.get_instance_id()] = 0
				_drop_grip(f.get_instance_id())
				note("lifted", f)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for q: Dictionary in marks:
		if near_flat(q.at, at, float(q.r)):
			return q.at
	for q: Dictionary in wells:
		if near_flat(q.at, at, float(cfg.radius_m)):
			return q.at
	return Vector3.INF


func busy() -> bool:
	return not marks.is_empty() or not wells.is_empty() or not _reply.is_empty()


func retire() -> void:
	super()
	trap.clear()
	held = -1.0
	coat = 0.0
	_reply.clear()
	marks.clear()
	pulls.clear()
	wells.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func paint(out: Array) -> void:
	Hearth.paint(self, out)


func glows() -> Array:
	var lights := []
	for q: Dictionary in wells:
		lights.append({"at": q.mid, "c": Hearth.AMBER, "e": float(q.hot) * 1.76, "r": 2.46})
		if lights.size() >= 3:
			break
	return lights
