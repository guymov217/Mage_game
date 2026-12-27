extends "res://scripts/duel/pairs/pair_forms.gd"
## Ice first catches both shins, Life first sets a hoop round one boot.
## No knee lock, no escalation to severing. Each control enters the
## room's immunity once, independently of how many thorns graze him.
const Care := preload("res://scripts/duel/pairs/life_suture.gd")
const Winter := preload("res://scripts/duel/pairs/winter_bind_art.gd")
var knots := {}
var helped := {}
var hedge := []
var plant := Vector3.INF
var root_at := 0.0
var jet := {}
var fan := {}
var _first := true
var _next := 0.0
var _bloomed := false
var _cover: StaticBody3D


func start() -> void:
	lasting = true
	_first = spec.subject == "ice"
	court.hits.landed.connect(_hit)
	court.solid.contacted.connect(_collided)
	super()


func help_friend(_f: Fighter, _at: Vector3) -> bool: return false
func tend(_dt: float) -> void: pass
func exposed(_at: Vector3, _radius: float) -> void: pass
func clear_work() -> void: pass


func shoot(draw: Callable) -> void:
	var p := throw_body(spec.subject, budget, _land, draw, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p == null:
		return
	p.can_sever = false
	p.hits = p.bounces + 1
	p.g = 0.0
	if _first:
		p.mass_kg = float(cfg.shard_kg)
		p.kind = "stab"
		p.heat = -1.0
	else:
		p.kind = "blunt"
	cue("shard_out" if _first else "hand_out", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if hit.get("fighter") != null:
		_reach(hit.fighter, hit.part, hit.at, hit.dir)
	else:
		note("splinters", hit.at)
		_crackle(hit.at, hit.normal)
		home.scar.mark(hit.at, 0.34, "frost")


func _crackle(at: Vector3, direction: Vector3) -> void:
	if not at.is_finite():
		return
	splash(at, direction, 13, 2.66, 0.078, Winter.ICE if _first else Winter.SAP, 0.3, 0.86)
	cue("ice_crack", at)


func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.severed and not p.missing


func _reach(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3) -> bool:
	if not home.can_hit(f) or not _live(p) or DuelDodge.passing(f):
		return false
	var id := f.get_instance_id()
	if Care.friendly(self, f):
		if helped.has(id):
			return false
		if help_friend(f, at):
			helped[id] = true
			return true
		return false
	if struck.has(id) or blocked.has(id):
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return false
	var stab := _first and spec.form == "bolt"
	var h := blow(f, p, at, way, budget * float(cfg.hit_k), spec.subject, "stab" if stab else "blunt")
	if h == null:
		return false
	h.set_meta(&"winter_bind", cast_id)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	if stab:
		h.set_meta(&"depth_k", float(cfg.depth))
		if is_instance_valid(Matter.current):
			Matter.current.add_part(p, "heat", -0.35)
		ClothLayer.frost(f, p, h.point, 0.55)
		note("pierced", p)
	else:
		eats(h, float(cfg.pit_m) * clampf(sqrt(spec.power), 0.74, 1.0))
	var recoil := float(cfg.recoil_mps) * clampf(sqrt(spec.power), 0.82, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	var flat := way.slide(UP).normalized()
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), recoil, Winter.mark(_first), spec.subject)
	note("chilled", f)
	_bind(f, at)
	return true


func _bind(f: Fighter, at: Vector3) -> void:
	if Knockback.guarded(f) or home.room.yields(f) <= 0.0:
		return
	var limbs := []
	if f is Creature:
		if (f as Creature).boss or (f as Creature).reactor().guarded():
			return
		var pad := Growth.lowest(f)
		if _live(pad):
			limbs.append(pad)
	else:
		for p: VoxelPart in RuneTrap.shins_of(f):
			if _live(p):
				limbs.append(p)
		if f.state != "stand" or f.in_air():
			return
	if limbs.is_empty():
		return
	limbs.sort_custom(func(a: VoxelPart, b: VoxelPart) -> bool:
		return a.global_position.distance_squared_to(at) < b.global_position.distance_squared_to(at))
	if not _first:
		limbs.resize(1)
	var leg_: VoxelPart = limbs.front()
	var foot := ground(leg_.global_position)
	if not foot.is_finite() or not sees(foot + UP * 0.14, leg_.global_position):
		return
	var secs := float(cfg.bind_s) * Tuning.f("combo.payload_share") * float(home.room.dazes(f)) * clampf(spec.power, 0.76, 1.0)
	if secs <= 0.0 or not RuneTrap.claim_control(f, secs):
		note("immune")
		return
	var id := f.get_instance_id()
	knots[id] = {"f": f, "p": leg_, "limbs": limbs, "foot": foot, "born": age, "end": age + secs,
		"origin": f.torso.global_position}
	if not _first and not f is Creature:
		f.set_meta(&"rime_hoop", self)
	home.scar.mark(foot, 0.29, "frost")
	cue("ice_grow", foot)
	note("bound" if _first else "hooped", leg_)
	_drag(knots[id], get_physics_process_delta_time())


func _drag(q: Dictionary, dt: float) -> void:
	var f: Fighter = q.f
	if f is Creature:
		f.stagger = maxf(f.stagger, dt * 1.8)
		return
	f.slow(dt * 2.8, float(cfg.step_k))
	# Pull the shins laterally, not the knee joints. The wearer can
	# still hop out of a single hoop, or use knockback to tear free.
	for leg_: VoxelPart in q.limbs:
		if not _live(leg_) or leg_.freeze:
			continue
		var back: Vector3 = (q.foot - leg_.global_position).slide(UP)
		if back.length() > float(cfg.slack_m):
			leg_.apply_central_impulse(back.limit_length(0.42) * leg_.mass * float(cfg.tug) * dt)


func _release(id: int, reason: String) -> void:
	if not knots.has(id):
		return
	var q: Dictionary = knots[id]
	knots.erase(id)
	if is_instance_valid(q.f):
		var f: Fighter = q.f
		if f.has_meta(&"rime_hoop") and is_same(f.get_meta(&"rime_hoop"), self):
			f.remove_meta(&"rime_hoop")
		if f.slow_timer <= 0.066 and is_equal_approx(f.slow_factor, float(cfg.step_k)):
			f.slow_timer = 0.0
	if not retired:
		_crackle(q.foot + UP * 0.17, UP)
		note(reason, q.foot)


# The living vine can be cut by a rescue. Leave shelter, a friendly
# frost cap and the room's existing control immunity completely alone.
func free_life_bond(f: Fighter) -> bool:
	if retired or not is_instance_valid(f) or not knots.has(f.get_instance_id()):
		return false
	_release(f.get_instance_id(), "rescued")
	return true


func _pull(dt: float) -> void:
	for id: int in knots.keys():
		var q: Dictionary = knots[id]
		if not is_instance_valid(q.f) or not home.can_hit(q.f) or not _live(q.p):
			_release(id, "lost")
			continue
		var f: Fighter = q.f
		if age >= float(q.end):
			_release(id, "crumbled")
		elif DuelDodge.passing(f) or f.torso.global_position.distance_to(q.origin) > float(cfg.tear_m) or (not f is Creature and f.state != "stand"):
			_release(id, "torn")
		else:
			_drag(q, dt)


func _hit(h: HitEvent, f: Fighter, p: VoxelPart, _result: Dictionary) -> void:
	if retired or h.kind != "blunt" or int(h.get_meta(&"winter_bind", -1)) == cast_id:
		return
	var id := f.get_instance_id()
	if not knots.has(id) or p not in knots[id].limbs:
		return
	if h.momentum() >= float(cfg.break_j):
		_release(id, "snapped")


func _collided(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or p.ward_hit:
		return
	if is_instance_valid(_cover) and is_same(hit.get("collider"), _cover):
		drop_cover()
		note("blocked_shot")
		return
	if p.kind == "blunt" and p not in thrown and hit.get("fighter") != null:
		var f: Fighter = hit.fighter
		var id := f.get_instance_id()
		if knots.has(id) and hit.get("part") in knots[id].limbs and maxf(float(hit.get("J", 0.0)), p.mass_kg * float(hit.get("speed", 0.0))) >= float(cfg.break_j):
			_release(id, "snapped")


func sweep(centre: Vector3, radius: float, fan_: bool, self_ok := false) -> void:
	var rescues := 0
	for q: Array in near(centre, radius, self_ok):
		var f: Fighter = q[0]
		var at := skin_at(f, centre)
		var d := (at - centre).slide(UP)
		if fan_ and d.normalized().dot(flat_aim()) < cos(deg_to_rad(float(cfg.fan_deg))):
			continue
		if Care.friendly(self, f) and fan_ and rescues >= 3:
			continue
		if _reach(f, q[2], at, d) and Care.friendly(self, f):
			rescues += 1
	fan = {"at": centre, "r": radius, "born": age, "fan": fan_}
	cue("ice_grow", centre)


func fence() -> void:
	for foot: Vector3 in row(int(cfg.wall_n), float(cfg.wall_half)):
		if sees(ev.tip, foot + UP):
			hedge.append(foot)
	cue("ice_grow", ev.lock_point)


func trap_at() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.16):
		set_trap(at, float(cfg.rune_m))
		cue("rune_carve", at)


func stand_pod() -> void:
	var at := spot_ahead()
	if not at.is_finite() or not sees(ev.tip, at + UP * 0.21):
		return
	plant = at
	root_at = age
	cue("chunk_rise", at)


func _grow_cover() -> void:
	# Reserve only clear floor. Never insert a collider through its victim.
	var pod := CapsuleShape3D.new()
	pod.radius = float(cfg.pod_r)
	pod.height = float(cfg.pod_h)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = pod
	query.collision_mask = MASK | VoxelPart.LAYER_BODY
	query.transform = Transform3D(Basis.IDENTITY, plant + UP * (pod.height * 0.5 + 0.053))
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		plant = Vector3.INF
		note("no_room")
		return
	_cover = StaticBody3D.new()
	_cover.collision_layer = VoxelPart.LAYER_WORLD
	_cover.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = pod
	_cover.add_child(cs)
	_cover.position = to_local(query.transform.origin)
	add_child(_cover)
	note("cover", plant)


func drop_cover() -> void:
	if is_instance_valid(_cover):
		_cover.collision_layer = 0
		_cover.queue_free()
		_cover = null
	if plant.is_finite() and not retired:
		_crackle(plant + UP, UP)
	plant = Vector3.INF


func _field() -> void:
	if not trap.is_empty() and age >= float(trap.arm):
		var f := sprung(true)
		if f == null and near_flat(trap.at, feet_point(), float(trap.r)) and not source.in_air():
			f = source
		if f != null:
			var foot: Vector3 = trap.at
			var p := brushes(f, foot + UP * 0.55, float(trap.r) + 0.51)
			if p != null and sees(foot + UP * 0.19, p.global_position):
				trap.clear()
				_reach(f, p, p.global_position, p.global_position - foot)
	if not hedge.is_empty() and age >= float(cfg.arm_s):
		if age > float(cfg.wall_s):
			hedge.clear()
		else:
			for foot: Vector3 in hedge:
				for q: Array in near(foot + UP * 0.81, float(cfg.wall_m), true):
					_reach(q[0], q[2], skin_at(q[0], foot + UP), flat_aim())
	if plant.is_finite():
		if age - root_at >= float(cfg.pod_s):
			drop_cover()
		elif not _bloomed and age - root_at >= float(cfg.bud_s):
			_bloomed = true
			sweep(plant + UP * 0.7, float(cfg.raise_m), false)
			if _first:
				_grow_cover()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	for p: SolidPieces.Piece in thrown:
		# Do not pre-empt the next real cover collision when looking
		# ahead for a friendly shell or a stump seal.
		if not p.in_flight() or not sees(p.pos, p.pos + p.vel * get_physics_process_delta_time() * 2.5):
			continue
		var found := meet_friend(p)
		if not found.is_empty():
			_land(p, found)
	if held >= 0.0:
		jet = stream(dt)
		if not jet.is_empty() and jet.hit.get("fighter") != null:
			_reach(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if age >= _next:
		_next = age + float(cfg.scan_s)
		_field()
	_pull(dt)
	tend(dt)
	if not fan.is_empty() and age - float(fan.born) > 0.48:
		fan.clear()


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("melted")
			_crackle(p.pos, UP)
	for id: int in knots.keys():
		var q: Dictionary = knots[id]
		if is_instance_valid(q.f) and (near_flat(q.foot, at, r) or brushes(q.f, at, r) in q.limbs):
			_release(id, "melted")
	for foot: Vector3 in hedge.duplicate():
		if near_flat(foot, at, r):
			hedge.erase(foot)
			_crackle(foot, UP)
	if plant.is_finite() and near_flat(plant, at, r + float(cfg.pod_r)):
		drop_cover()
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap.clear()
	exposed(at, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for foot: Vector3 in hedge:
		if near_flat(foot, at, float(cfg.wall_m)):
			return foot
	return Vector3.INF


func busy() -> bool:
	return not hedge.is_empty() or not knots.is_empty() or plant.is_finite() or not fan.is_empty()


func retire() -> void:
	retired = true
	held = -1.0
	coat = 0.0
	drop_cover()
	hedge.clear()
	trap.clear()
	jet.clear()
	fan.clear()
	for id: int in knots.keys():
		_release(id, "retired")
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
	clear_work()


func _exit_tree() -> void:
	retire()
	super()
