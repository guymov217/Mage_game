extends "res://scripts/duel/pairs/well_cast.gd"
## One walking core per line. The hand spends the original contact,
## any subsequent pull only transports bodies, spent shards and ammo.
const Hand := preload("res://scripts/duel/pairs/weight_hand.gd")
const HELD := &"trawl_load"
var _look_at := Vector3.INF
var _next_aim := 0.0


func release_look() -> Dictionary:
	return Hand.look()


func bolt() -> void:
	var p := throw_body("telekinesis", budget, _arrive, Hand.jet, ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.kind = "blunt"
		p.g = 0.0
		p.g_after = 0.0
		p.can_sever = false
	cue("hand_out", ev.tip)


func _point(at: Vector3, r: float, k: float, wait := 0.0, single := 0) -> void:
	var delay := float(cfg.warn_s) if spec.form == "bolt" else wait
	super(at, r, k, delay, single)


func burst() -> void:
	var start_at := feet_point()
	for i: int in [0, -1, 1]:
		var d := flat_aim().rotated(UP, i * 0.65)
		var spot := ground(start_at + d * float(cfg.blast_m))
		if spot.is_finite() and sees(start_at + UP * 0.45, spot + UP * 0.45):
			_point(spot, float(cfg.burst_m), 0.69, 0.16)


func wall() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.32):
		_point(at, float(cfg.wall_m), 0.84, float(cfg.arm_s))


func _lane(dt: float) -> void:
	jet = stream(dt)
	if _sampled or jet.is_empty():
		return
	var f: Fighter = jet.hit.get("fighter")
	_sampled = true
	if is_instance_valid(f) and (not eligible(f) or warded(f, jet.dir, jet.to, "telekinesis")):
		return
	var spot := ground(jet.to - jet.dir * 0.14 if not jet.hit.is_empty() else ev.lock_point)
	if spot.is_finite() and sees(jet.from, spot + UP * 0.46):
		_point(spot, 1.04, 0.88, 0.08)


func _impact(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float, _frozen: bool) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(p) or p.missing or p.severed or p.fighter != f:
		return false
	d = d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, d, at, "telekinesis"):
		return false
	var impulse := budget * maxf(Tuning.f("combo.min_body_impact"), k * float(cfg.hit_k))
	var h := blow(f, p, at, d, impulse, "telekinesis")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"mark_motion", "hand")
	eats(h, float(cfg.pit_m) * clampf(sqrt(k * spec.power), 0.61, 1.0))
	var forward := d.slide(UP).normalized()
	# The ordinary TK knockback would install another grab. The well
	# owns the only control, the contact gets a plain controlled nudge.
	pay_off(f, forward if not forward.is_zero_approx() else flat_aim(), float(cfg.push_mps) * sqrt(k) / maxf(0.1, Tuning.f("knockback.gain_hit")), Hand.print_of(), "arcane")
	note("pressure", f.get_instance_id())
	if spec.form == "imbue":
		note("returned", f.get_instance_id())
	cue("hand_out", h.point)
	return true


func _catch(q: Dictionary, r: float) -> void:
	if q.spent or spec.form == "bolt":
		return
	var a: Vector3 = q.at + UP * 0.82
	var closest := r
	var target: Fighter
	var part: VoxelPart
	for f: Fighter in others():
		if not eligible(f, q.single) or struck.has(f.get_instance_id()):
			continue
		var gap := flat_gap(f, q.at)
		if gap > closest:
			continue
		var p := brushes(f, a, r + 0.74) if f is Creature else f.torso
		if p != null and absf(p.global_position.y - a.y) <= 1.86 and sees(a, p.global_position):
			target = f
			part = p
			closest = gap
	if target != null:
		var at := part.global_position if not target is Creature else skin_at(target, a)
		q.spent = _impact(target, part, at, flat_aim(), q.k, false)


func imbue() -> void:
	super()
	# The heel sweep exists before a hit. The caster-only filter makes
	# this a cargo well. The answering hand still belongs to the sender.
	_point(feet_point(), 0.94, 0.42, 0.0, source.get_instance_id())


func _open(q: Dictionary) -> void:
	var time := Tuning.f("combo.trawl.hold_s")
	if spec.form in ["bolt", "burst", "rune", "imbue"]:
		time *= 0.76
	if spec.form == "imbue" and q.single == source.get_instance_id():
		time = minf(spec.duration_s, time * 2.0)
		q.spent = true
	q["end"] = age + time
	q.t = age
	q["axis"] = flat_aim()
	q["lift"] = float(cfg.lift_m) if spec.form == "raise" else float(cfg.core_m)
	q["origin"] = q.at
	q["drift"] = Vector3.ZERO
	q["travel"] = 0.0
	q["loose"] = []
	q["spent"] = q.get("spent", false)
	q.radius = minf(Tuning.f("telekinesis.reach"), float(cfg.pull_m) * clampf(sqrt(spec.power * float(q.k)), 0.73, 1.08))
	if spec.form == "nova":
		q.axis = ((q.at as Vector3) - feet_point()).slide(UP).normalized()
		q.radius = minf(1.28, float(q.radius))
	if spec.form == "burst":
		q.axis = ((q.at as Vector3) - feet_point()).slide(UP).normalized()
	_catch(q, q.r)
	if spec.form == "imbue":
		q.at = feet_point()
		q.origin = q.at
		q.radius = 1.07
	if not sees(q.at + UP * 0.075, q.at + UP * float(q.lift)):
		note("covered")
		return
	fields.append(q)
	note("rolling", q.at)
	cue("charge_hum_rise", q.at)


func _goal(q: Dictionary) -> Vector3:
	var here := feet_point()
	match spec.form:
		"wall":
			var side := flat_aim().cross(UP)
			var dir := 1.0 if float(q.travel) < float(cfg.sweep_m) else -1.0
			return q.origin + side * dir * float(cfg.sweep_m)
		"burst":
			return q.origin + q.axis * float(cfg.sweep_m)
		"nova":
			return here + (q.axis as Vector3).rotated(UP, age * 1.02) * float(cfg.ring_m)
		"raise":
			return q.origin
		"imbue":
			return here
		"rune":
			return here + flat_aim() * 0.73
	if age >= _next_aim or not _look_at.is_finite():
		_next_aim = age + float(cfg.aim_s)
		_look_at = ev.lock_point
		if ev.aim_fn.is_valid():
			_look_at = ev.aim_fn.call()
		elif is_instance_valid(duel) and source.slot >= 0 and source.slot < duel.cams.size() and is_instance_valid(duel.cams[source.slot]):
			var ray: Dictionary = duel.cams[source.slot].aim_hit()
			if ray.get("collider") != null:
				_look_at = ray.point
	return _look_at if _look_at.is_finite() else q.at


func _advance(q: Dictionary, dt: float) -> bool:
	var old: Vector3 = q.at
	var aim := _goal(q)
	aim.y = old.y
	var step_m := Tuning.f("combo.trawl.speed_mps") * dt
	var at := ground(old.move_toward(aim, step_m), 0.27)
	var h := UP * float(q.lift)
	if not at.is_finite() or absf(at.y - old.y) > 0.092 or not sees(old + h, at + h) or not sees(source.torso.global_position, at + h):
		note("covered", old)
		return false
	q.travel += old.distance_to(at)
	q.drift = (at - old).slide(UP) / maxf(dt, 0.0001)
	q.at = at
	return true


func _inside(f: Fighter, q: Dictionary) -> bool:
	if not super(f, q):
		return false
	var ward := DuelWard.of_fighter(f)
	return not is_instance_valid(ward) or not ward.up


func guide(s: Dictionary, dt: float) -> bool:
	var f: Fighter = s.f
	var drift: Vector3 = s.well.drift
	var delta: Vector3 = ((s.well.at as Vector3) - f.torso.global_position).slide(UP)
	var side := drift.normalized().cross(UP)
	if absf(side.dot(f.last_move)) > 0.63:
		note("crossed", f)
		return false
	var speed := minf(Tuning.f("combo.max_push"), float(cfg.roll_mps))
	var strength := clampf(spec.power * Tuning.f("combo.payload_share"), 0.25, 1.0)
	var desired := (delta * 3.52 + drift * 0.76).limit_length(speed)
	return carry(f, desired, float(cfg.accel) * strength, dt)


func _shards(q: Dictionary) -> void:
	if collected.size() >= mini(int(cfg.pile_n), Tuning.i("duel.loose_pieces_cap")):
		return
	for p: SolidPieces.Piece in court.solid.pieces:
		if collected.size() >= mini(int(cfg.pile_n), Tuning.i("duel.loose_pieces_cap")):
			break
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.energy or p.ward_hit or p.fade_s > 0.0 or p.vel.length() > 4.0:
			continue
		if collected.has(p.get_instance_id()) or p.has_meta(HELD) or p.has_meta(&"catcher_hold") or p.has_meta(&"water_globe") or p.has_meta(&"unique_pair"):
			continue
		if p.pos.distance_to(q.at) > float(q.radius) or not sees(q.at + UP * 0.24, p.pos):
			continue
		p.set_meta(HELD, cast_id)
		p.hits = maxi(p.hits, 1)
		p.bounces = 0
		q.loose.append(p)
		collected[p.get_instance_id()] = true
		note("shard", p.id)


func _heap(q: Dictionary, dt: float, read: bool) -> void:
	if read:
		_collect(q)
		_shards(q)
	var centre: Vector3 = q.at + UP * float(q.lift)
	var i := 0
	for e: Dictionary in q.stock.duplicate():
		if not Cargo.live(self, e):
			q.stock.erase(e)
			continue
		var socket := centre + Vector3.RIGHT.rotated(UP, i * 2.39 + age * 2.72) * 0.21 + UP * (i % 3) * 0.14
		var p: Vector3 = e.where
		var at := p.move_toward(socket, dt * 4.81)
		if not _free_spot(e, at) or not Cargo.move(self, e, at):
			_drop(q, e, false)
		else:
			i += 1
			note_once()
	for p: SolidPieces.Piece in q.loose.duplicate():
		if p.state not in [SolidPieces.REST, SolidPieces.LOOSE] or p.get_meta(HELD, -1) != cast_id or not sees(centre, p.pos):
			_release_piece(q, p)
			continue
		var socket := centre + Vector3.RIGHT.rotated(UP, i * 2.39 + age * 2.72) * 0.26 + UP * (i % 3) * 0.093
		p.state = SolidPieces.LOOSE
		p.ground = false
		p.rest_t = 0.0
		p.vel = ((socket - p.pos) * 8.9 + q.drift).limit_length(4.86)
		i += 1


func note_once() -> void:
	if not told.has("packed"):
		note("packed")
		cue("brand_clang", source.torso.global_position)


func _release_piece(q: Dictionary, p: SolidPieces.Piece) -> void:
	q.loose.erase(p)
	if p.get_meta(HELD, -1) == cast_id:
		p.remove_meta(HELD)
		if p.state in [SolidPieces.REST, SolidPieces.LOOSE]:
			p.vel = p.vel.slide(UP) * 0.12


func refresh(q: Dictionary, dt: float, read: bool) -> void:
	if not _advance(q, dt):
		finish(q)
		return
	if read:
		_catch(q, minf(1.18, float(q.r)))
	super(q, dt, read)


func closed(q: Dictionary) -> void:
	for p: SolidPieces.Piece in q.loose.duplicate():
		_release_piece(q, p)
	super(q)
	note("dropped", q.at)


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	_deflect(at, r)
	for q: Dictionary in marks.duplicate():
		if q.at.distance_to(at) < r + 0.46:
			marks.erase(q)
			note("broken", q.at)
	for q: Dictionary in fields.duplicate():
		var centre: Vector3 = q.at + UP * float(q.lift)
		if centre.distance_to(at) < r + 0.54 and sees(centre, at + UP * 0.04):
			if spec.form == "imbue":
				coat = 0.0
			finish(q)
			note("broken", q.at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "levitation":
		for f: Fighter in others():
			if eligible(f) and brushes(f, at, r) != null:
				used[f.get_instance_id()] = true
				_let_go(f.get_instance_id())


func paint(out: Array) -> void:
	Hand.seals(self, out)
	for q: Dictionary in marks:
		Hand.sign_at(self, q, out)
	for q: Dictionary in fields:
		Hand.rolling(self, q, out)
