extends "res://scripts/duel/pairs/pair_forms.gd"
## Shared contact law for Earth and Life. The first collision, never the
## original crosshair, decides where a deflected stone ends its flight.
const Bloom := preload("res://scripts/duel/pairs/earth_bloom.gd")
var posts := []
var lash := {}
var sustain_lash := false
var pulse := []
var _contacted := false
var _reply := {}
var _gate_check := 0.0


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return Bloom.flare(spec.subject == "earth")


func eligible(f: Fighter) -> bool:
	return is_instance_valid(f) and f != source and is_instance_valid(source) and source.alive \
		and f.alive and home.can_hit(f) and is_instance_valid(f.torso) and (f is Creature or not friend(f)) \
		and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id())


func ankle(f: Fighter, from: Vector3) -> VoxelPart:
	var found: VoxelPart
	var best := INF
	for p: VoxelPart in RuneTrap.shins_of(f):
		if is_instance_valid(p) and not p.severed and not p.missing:
			var d := from.distance_squared_to(p.global_position)
			if d < best:
				best = d
				found = p
	return found if found != null else Growth.lowest(f)


## One blunt, non-cutting hit per opponent. The recoil uses room and boss
## scaling. A returning coat, a fan and a lash all draw on this same budget.
func knock(f: Fighter, part: VoxelPart, at: Vector3, way: Vector3, k := 1.0) -> bool:
	if not eligible(f) or struck.has(f.get_instance_id()) or not is_instance_valid(part) or part.severed or part.missing:
		return false
	var dir := way.normalized() if not way.is_zero_approx() else flat_aim()
	if warded(f, dir, at, spec.subject):
		return false
	var h := blow(f, part, at, dir, budget * float(cfg.hit_k) * k, "earth")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	KnockbackModel.set_push(h, 0.23)
	eats(h, float(cfg.bite_m) * sqrt(k))
	var push := dir.slide(UP).normalized()
	if push.is_zero_approx():
		push = flat_aim()
	var v := float(cfg.push_mps) * clampf(sqrt(k * spec.power), 0.71, 1.0)
	pay_off(f, (push + UP * 0.09).normalized(), v / maxf(0.1, Tuning.f("knockback.gain_hit")),
		Bloom.stain(spec.subject == "earth"), "earth")
	note("husk", f)
	cue("impact_earth", h.point)
	splash(h.point, UP - dir * 0.58, 10, 2.5, 0.059, Bloom.SHELL, 0.11)
	return true


func bolt() -> void:
	var heavy := spec.subject == "earth"
	var shape := Bloom.weight if heavy else Bloom.kernel
	var p := throw_body("earth", budget * (1.0 if heavy else float(cfg.hit_k)), _land, shape, ev.tip, ev.aim_dir, float(cfg.bolt_mps))
	if p != null:
		# Let the engine sweep, Ward, scatter props and deflect. Body trauma
		# belongs to knock(), never to both the engine and the pair.
		p.hits = p.bounces + 1
		p.kind = "blunt"
		p.can_sever = false
	cue("stone_whistle", ev.tip)


func _land(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if not p.has_meta(&"singed_husk"):
		meet(hit, hit.dir, 1.0)
	elif hit.get("fighter") != null:
		knock(hit.fighter, hit.part, hit.at, hit.dir, 0.72)


func beam() -> void:
	super()
	# A tap must still sample one real contact. Subsequent frames move
	# the trailing lash but cannot spend the weight a second time.
	_lash(stream(0.0))


func _lash(line: Dictionary) -> void:
	lash = line
	if line.is_empty() or _contacted or line.hit.is_empty():
		return
	_contacted = true
	meet(line.hit, line.dir, 0.91)


func meet(_hit: Dictionary, _dir: Vector3, _k: float) -> void:
	pass


func wall() -> void:
	posts = row(int(cfg.wall_n), float(cfg.wall_half_m))
	if not posts.is_empty():
		cue("chunk_rise", posts[posts.size() >> 1])


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite() and sees(ev.tip, foot + UP * 0.28):
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func imbue() -> void:
	set_coat(_shed)
	cue("orb_seat", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p) or not source.alive:
		return
	coat = 0.0
	_reply = coat_hit(h, p.global_position)
	note("shed", p)


func _answer() -> void:
	var reply := _reply
	_reply = {}
	for f: Fighter in others():
		if not coat_from(f, reply) or not eligible(f):
			continue
		var part := brushes(f, reply.at, float(cfg.coat_m))
		if part != null and sees(reply.at, part.global_position):
			var d := (reply.at as Vector3).direction_to(part.global_position)
			meet({"fighter": f, "part": part, "at": part.global_position}, d, 0.73)
		return


func flash(at: Vector3, way: Vector3, span: float, fan := false) -> void:
	pulse.append({"at": at, "way": way, "span": span, "born": age, "fan": fan})


func crossing(_f: Fighter, _foot: Vector3, _rune: bool) -> void:
	pass


func _watch_floor() -> void:
	if not trap.is_empty():
		var f := sprung(true)
		if eligible(f) and sees(trap.at + UP * 0.2, skin_at(f, trap.at)):
			var here: Vector3 = trap.at
			trap = {}
			crossing(f, here, true)
	if posts.is_empty() or age < _gate_check or age < float(cfg.windup_s):
		return
	_gate_check = age + 0.034
	for f: Fighter in others():
		if not eligible(f) or f.in_air():
			continue
		var best := float(cfg.gate_m)
		var point := Vector3.INF
		for at: Vector3 in posts:
			var gap := flat_gap(f, at)
			if gap <= best and sees(at + UP * 0.53, skin_at(f, at)):
				best = gap
				point = at
		if point.is_finite():
			posts.clear()
			crossing(f, point, false)
			return


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		if not retired:
			retire()
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
	if held >= 0.0:
		if not sustain_lash and held > float(cfg.stream_s):
			held = -1.0
			lash = {}
		else:
			_lash(stream(dt))
	if not _reply.is_empty():
		_answer()
	if age >= spec.duration_s:
		posts.clear()
	pulse = pulse.filter(func(w): return age - float(w.born) < 0.48)
	_watch_floor()


func retire() -> void:
	super()
	posts.clear()
	_reply.clear()
	pulse.clear()
	lash.clear()
	trap = {}
	coat = 0.0
	held = -1.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func busy() -> bool:
	return not posts.is_empty() or not pulse.is_empty() or not _reply.is_empty()


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in posts:
		if near_flat(foot, at, float(cfg.gate_m)):
			return foot
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	return Vector3.INF


func gust(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r:
			var side := 1.0 if p.vel.cross(p.pos - at).y >= 0.0 else -1.0
			p.vel = p.vel.rotated(UP, side * deg_to_rad(float(cfg.drift_deg)))
			note("diverted", p.pos)


func flame(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and at.distance_to(p.pos) <= r:
			p.set_meta(&"singed_husk", true)
			note("scorched", p.pos)
	for foot: Vector3 in posts.duplicate():
		if Geometry3D.get_closest_point_to_segment(at, foot, foot + UP * 1.67).distance_to(at) <= r:
			posts.erase(foot)
			note("burned", foot)
	if not trap.is_empty() and near_flat(trap.at, at, r):
		trap = {}
		note("burned", at)
	if coat > 0.0 and is_instance_valid(source) and brushes(source, at, r) != null:
		coat = 0.0
		note("burned", at)


func paint(out: Array) -> void:
	Bloom.base(self, out)
