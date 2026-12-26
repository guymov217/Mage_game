extends "res://scripts/duel/pairs/pair_forms.gd"
## Life then Blood: Leech. A green seed strikes once. Only a wound that
## was already open can feed a returning vine. The caster pays ordinary
## Life mana through Grammar. No second price or mana transfer here.
const Vine := preload("res://scripts/duel/pairs/leech_vine.gd")
const Art := preload("res://scripts/duel/pairs/leech_art.gd")
var vines: Array = []
var beds: Array = []
var shoots: Array = []
var mended := {}
var jet := {}
var _answer := {}
var drunk := 0.0
var returned := 0.0
var closed := 0.0


func release_look() -> Dictionary:
	return {"chunks": Art.LEAVES, "sparks": [Art.SAP, Art.RED], "shape": "leaf", "light": Art.LIME, "n": 15}


func busy() -> bool:
	return not vines.is_empty() or not beds.is_empty() or not shoots.is_empty() or not _answer.is_empty()


func bolt() -> void:
	var p := throw_body("life", budget, _meet, Art.pod, ev.tip, ev.aim_dir, by_size("speed_mps"))
	if p != null:
		p.can_sever = false
		p.hits = p.bounces + 1
	cue("vine_out", ev.tip)


func _meet(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit:
		note("ward")
		return
	var at: Vector3 = hit.at
	splash(at, -hit.dir + UP, 10, 2.85, 0.066, Art.LEAVES)
	if hit.get("fighter") != null:
		_seed(hit.fighter, hit.part, at, hit.dir)
	else:
		note("spent_seed", at)
		cue("root_snap", at)


func burst() -> void:
	var at := source.torso.global_position
	var r := float(cfg.burst_m)
	var half := deg_to_rad(float(cfg.burst_half_deg))
	for i in range(-3, 4):
		_shoot(at, at + flat_aim().rotated(UP, half * i / 3.0) * r)
	_reach(at, r, half)
	cue("vine_out", at)


func nova() -> void:
	var at := source.torso.global_position - UP * 0.23
	for i in 14:
		_shoot(at, at + flat_aim().rotated(UP, TAU * i / 14.0) * spec.radius_m)
	_reach(at, spec.radius_m)
	cue("root_burst", at)


func _shoot(a: Vector3, b: Vector3) -> void:
	var wall := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK))
	shoots.append({"a": a, "b": wall.get("position", b), "born": age})


func wall() -> void:
	var mid := spot_ahead()
	if not mid.is_finite():
		return
	for foot: Vector3 in row(int(cfg.wall_n), spec.radius_m * float(cfg.wall_k)):
		if sees(mid + UP * 0.14, foot + UP * 0.14):
			_plant(foot, float(cfg.wall_m))
	cue("root_creep", mid)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite():
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		_plant(at, float(cfg.reach_m))
		cue("vine_out", at)


func _plant(at: Vector3, r: float) -> void:
	lasting = true
	beds.append({"at": at, "r": r, "n": beds.size(), "h": 1.72 if spec.form == "raise" else 0.94})


func imbue() -> void:
	set_coat(_shed)
	cue("hand_open", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p)
	cue("root_snap", p.global_position)
	splash(p.global_position, -h.velocity.normalized(), 12, 2.5, 0.063, Art.LEAVES)
	# landed fires inside HitQueue.drain(). Spend the coat immediately,
	# but never enqueue a new blow during that iteration.
	for q: Array in near(p.global_position, float(cfg.coat_m)):
		var f: Fighter = q[0]
		if f.slot == h.caster_id and not friend(f):
			_answer = {"at": p.global_position, "who": f}
			break


func _reach(at: Vector3, r: float, half := PI, only: Fighter = null) -> void:
	for q: Array in near(at, r):
		var f: Fighter = q[0]
		if (only != null and only != f) or _met(f):
			continue
		var to := skin_at(f, at)
		var dir := at.direction_to(to)
		if half < PI and dir.slide(UP).angle_to(flat_aim()) > half:
			continue
		if spec.form in ["raise", "wall", "imbue"]:
			_shoot(at, to)
		_seed(f, q[2], to, dir)


func _met(f: Fighter) -> bool:
	var id := f.get_instance_id()
	return struck.has(id) or blocked.has(id) or mended.has(id)


func _seed(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3) -> void:
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.severed or p.missing or _met(f) or DuelDodge.passing(f):
		return
	# Snapshot before the blow enters the queue. A bruise or a new cut
	# from this same pod never qualifies it to start drinking.
	var wound := Vine.nearest(f, at, spec.form == "rune")
	if friend(f):
		mended[f.get_instance_id()] = true
		if wound != null:
			Vine.close(wound, wound.bleed + wound.artery)
			note("sealed", wound)
			cue("orb_seat", wound.global_position)
			splash(wound.global_position, UP, 12, 1.5, 0.062, Art.LEAVES)
		return
	var dir := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f, dir, at, "life"):
		return
	var h := blow(f, p, at, dir, budget * float(cfg.hit_k), "life")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.groove_m) * clampf(sqrt(spec.power), 0.6, 1.0))
	if wound != null and sees(ev.caster.tip(), wound.global_position):
		_attach(f, wound)
	else:
		note("dry", f)
	var flat := dir.slide(UP).normalized()
	var speed := float(cfg.recoil_mps) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat if not flat.is_zero_approx() else flat_aim(), speed, {"kind": "plaster", "colors": Art.LEAVES,
		"fill": 0.14, "size": 0.042, "climb_s": 0.1, "burn_s": 0.14, "linger_s": 0.39, "top": 0.7}, "life")


func _attach(f: Fighter, wound: VoxelPart) -> void:
	if drunk >= float(cfg.cap_blood) or float(home.room.yields(f)) <= 0.0:
		return
	var knot := hold(f, wound.global_position, float(cfg.max_s), {"limbs": [wound], "colors": Art.LEAVES,
		"strands": 1, "width_m": 0.048, "slow": float(cfg.grip_slow)})
	if knot == null:
		note("immune", f)
		return
	var v := Vine.new()
	v.attach(self, f, wound, knot)
	vines.append(v)
	note("latched", wound)
	cue("hand_close", wound.global_position)


func work(dt: float) -> void:
	if not _answer.is_empty():
		var reply := _answer
		_answer = {}
		if not retired and is_instance_valid(source) and source.alive and is_instance_valid(reply.who) and not friend(reply.who):
			_reach(reply.at, float(cfg.coat_m), PI, reply.who)
	for p: SolidPieces.Piece in thrown:
		var hit := meet_friend(p)
		if not hit.is_empty() and sees(p.pos, hit.at):
			_meet(p, hit)
	shoots = shoots.filter(func(s): return age - float(s.born) < 0.35)
	jet = stream(dt)
	if not jet.is_empty() and jet.hit.get("fighter") != null:
		_seed(jet.hit.fighter, jet.hit.part, jet.to, jet.dir)
	if retired or age > spec.duration_s:
		beds.clear()
	if age >= float(cfg.root_s):
		for s: Dictionary in beds:
			_reach(s.at + UP * float(s.h) * 0.61, float(s.r))
	var f := sprung()
	if f != null:
		var at: Vector3 = trap.at
		trap.clear()
		var p := leg(f)
		if is_instance_valid(p):
			var to := skin_at(f, at) if f is Creature else p.global_position
			if sees(at + UP * 0.08, to):
				_shoot(at, to)
				_seed(f, p, to, flat_aim() + UP * 0.28)
	for v: Vine in vines.duplicate():
		if spec.form == "beam" and (jet.is_empty() or jet.hit.get("fighter") != v.victim):
			v.snap("let_go")
		v.advance(dt)
		if v.done():
			vines.erase(v)
			v.queue_free()


func retire() -> void:
	super()
	_answer.clear()
	coat = 0.0
	beds.clear()
	trap.clear()
	for v: Vine in vines:
		v.snap("retired")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for v: Vine in vines:
		v.intercept(a, b, r, "cut")
	_prune(b, r, "pruned")


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("burnt", p.pos)
			splash(p.pos, UP, 10, 2.35, 0.06, [Art.RED, Art.SAP])
	for v: Vine in vines:
		v.intercept(at, at + UP * 0.001, r, "burnt")
	_prune(at, r, "burnt")


func _prune(at: Vector3, r: float, why: String) -> void:
	for s: Dictionary in beds.duplicate():
		var q := Geometry3D.get_closest_point_to_segment(at, s.at, s.at + UP * float(s.h))
		if q.distance_to(at) <= r and sees(at, q):
			beds.erase(s)
			note(why, q)
			splash(q, UP, 12, 2.0, 0.075, Art.LEAVES)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note(why, at)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "life":
		for v: Vine in vines:
			v.mend(at, r)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for s: Dictionary in beds:
		if near_flat(s.at, at, float(s.r)):
			return s.at
	return Vector3.INF


func paint(out: Array) -> void:
	Art.paint(self, out)
