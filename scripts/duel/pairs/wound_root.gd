extends "res://scripts/duel/pairs/razor.gd"
## Blades then Life. The second edge can only revisit the local line of
## a landed cut. A bundle shares its expiry, control, pull and tear.
const Sprout := preload("res://scripts/duel/pairs/wound_root_art.gd")
var knots := {}
var _claimed := {}
var _flights := []
var _pending := -1.0
var _bare := false
var _tearing := false
var _sleeve: VoxelPart
var _trap_anchor := Vector3.INF


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.GOLD, Sprout.JADE], "sparks": [Sprout.PITH, Sprout.SAP],
		"shape": "shard", "n": 13, "light": Sprout.SAP}


func _drawing() -> Callable: return Sprout.flying.bind(is_instance_valid(court.hud) and bool(court.hud.reduce_motion))
func _impact_colors() -> Array: return [Sprout.PITH, Art.GOLD, Sprout.SAP]
func _flash() -> Dictionary: return Sprout.flash()
func paint(out: Array) -> void: Sprout.paint(self, out)
func glows() -> Array: return Sprout.glows(self)


func busy() -> bool:
	return super() or not knots.is_empty() or not _flights.is_empty() or age < _pending


func rune() -> void:
	super()
	if not trap.is_empty():
		_trap_anchor = trap.at


func burst() -> void:
	# Stagger the strokes. HitQueue otherwise merges three tilted impacts
	# on one body in one physics step into a single wound.
	for side: int in [0, -1, 1]:
		var dir := ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * side)
		_flights.append({"at": ev.tip, "dir": dir, "turn": side * 0.48, "due": _flights.size() * float(cfg.stagger_s)})
	_fly()
	cue("release_blades", ev.tip)


func _fly() -> void:
	while not _flights.is_empty() and age >= float(_flights[0].due):
		var shot: Dictionary = _flights.pop_front()
		_send(shot.at, shot.dir, 1.0 / 3.0, shot.turn)


func _send(at: Vector3, way: Vector3, k: float, turn := 0.0, speed := -1.0) -> void:
	var count := thrown.size()
	super(at, way, k, turn, speed)
	if spec.form == "burst" and thrown.size() > count:
		# SpellPhysics charges a fraction of the minimum Ward cost per blade.
		thrown.back().set_meta(&"ice_orbit_share", k)


func beam() -> void:
	super()
	cue("stone_whistle", ev.tip)
	# A tapped saw has one paid sample before the wand button rises.
	saw = stream(0.0)
	if not saw.is_empty() and saw.hit.get("fighter") != null:
		_slice(saw.hit.fighter, saw.hit.part, saw.hit.at, saw.dir, float(cfg.saw_k))
		_next = age + float(cfg.beat_s)


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired:
		return
	_bare = p.has_meta(&"blunted")
	super(p, hit, k, turn)
	_bare = false


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if retired or not is_instance_valid(f) or not home.can_hit(f) or DuelDodge.passing(f) or (not f is Creature and friend(f)):
		return
	# The unused portion belongs to that victim's one possible tear.
	var entry := float(cfg.entry_k)
	var remains := left_for(f) - (1.0 - entry) * budget
	if remains <= 0.05:
		return
	if spec.form == "nova":
		p = leg(f)
		if not is_instance_valid(p) or not sees(fan, p.global_position):
			return
		at = p.global_position
		way = fan.direction_to(at)
	super(f, p, at, way, minf(k * entry, remains / budget), turn)


func _prepare(h: HitEvent) -> void:
	if spec.form in ["wall", "rune", "raise", "imbue"] or _tearing:
		h.can_sever = false
	if _tearing:
		h.set_meta(&"root_tear", true)
		h.set_meta(&"bone_safe", true)
		h.set_meta(&"depth_k", float(cfg.depth[clampi(spec.size_class + 1, 1, 2)]))
	elif not _bare:
		h.set_meta(&"root_seed", get_instance_id())
		_pending = age + 0.16


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, result: Dictionary) -> void:
	if retired or not is_instance_valid(p) or not is_instance_valid(f) or f is Creature:
		return
	if h.get_meta(&"root_seed", 0) != get_instance_id() or not result.has("dmg") \
			or result.get("blocked", false) or result.get("clot", false):
		return
	super(h, f, p, result)


func _on_beast(p: VoxelPart, h: HitEvent) -> void:
	if h.has_meta(&"root_seed"):
		_on_body(h, p)


func _live(f: Fighter) -> bool:
	if not home.can_hit(f) or Knockback.guarded(f) or not is_instance_valid(source) or not source.alive:
		return false
	if f is Creature:
		return home.room.yields(f) > 0.0 and not (f as Creature).reactor().guarded()
	return not friend(f) and f.state == "stand"


func _on_body(h: HitEvent, p: VoxelPart) -> void:
	if retired or not is_instance_valid(p) or p.severed or p.missing or p.stone:
		return
	var f := p.fighter as Fighter
	if not _live(f) or DuelDodge.passing(f):
		return
	var id := f.get_instance_id()
	var s := Lips.open(p, h, cfg, true)
	var pos := Lips.place(s)
	var base: Vector3
	if spec.form == "imbue":
		if not is_instance_valid(_sleeve) or _sleeve.severed or _sleeve.missing:
			return
		base = _sleeve.global_position
		s["sleeve"] = _sleeve
	elif spec.form == "rune":
		base = _trap_anchor
	else:
		base = ground(pos, float(cfg.reach_floor_m))
	if not base.is_finite():
		return
	if not s.has("sleeve"):
		base += UP * 0.042
	if not sees(base, pos):
		return
	s["base"] = base
	s["born"] = age
	if not knots.has(id):
		if _claimed.has(id):
			return
		var span := float(cfg.hold_s) * Tuning.f("combo.payload_share") * clampf(spec.power, 0.52, 1.0) * float(home.room.dazes(f))
		if not RuneTrap.claim_control(f, span):
			return
		_claimed[id] = true
		knots[id] = {"f": f, "id": id, "threads": [], "rest": f.torso.global_position - base, "check": age + 0.12,
			"end": age + span, "force": 0.0, "born": age}
	var knot: Dictionary = knots[id]
	if knot.threads.size() >= int(cfg.max_threads):
		return
	knot.threads.append(s)
	note("rooted", f)
	note("threads", knot.threads.size())
	cue("root_grab", pos)


static func end_of(s: Dictionary) -> Vector3:
	if not s.has("sleeve"):
		return s.base
	if not is_instance_valid(s.sleeve):
		return Vector3.INF
	var p: VoxelPart = s.sleeve
	if p.severed or p.missing:
		return Vector3.INF
	return p.global_position


func _release(knot: Dictionary, why: String) -> void:
	knots.erase(knot.id)
	if why != "gone" and is_instance_valid(knot.f) and is_instance_valid(knot.f.torso):
		note(why, knot.f)
		cue("vine_snap", knot.f.torso.global_position)


func free_life_bond(f: Fighter) -> bool:
	if not is_instance_valid(f) or not knots.has(f.get_instance_id()):
		return false
	_release(knots[f.get_instance_id()], "rescued")
	return true


func _tear(knot: Dictionary) -> void:
	var s: Dictionary = knot.threads[0]
	var p: VoxelPart = s.p
	var at := Lips.place(s)
	var way: Vector3 = -(p.global_basis * s.out).normalized()
	var edge: Vector3 = p.global_basis * s.edge * float(s.len) * 2.0
	_release(knot, "torn")
	# No inherited sever permission, fresh control, or second push.
	_tearing = true
	var h := blow(knot.f, p, at, way, budget * (1.0 - float(cfg.entry_k)), "blades", "cut")
	_tearing = false
	if h != null:
		SpellHits.set_edge(h, edge)
		note("reopened", p)
		splash(at, -way, 10, 2.1, 0.035, _impact_colors(), 0.8)


func _strain(knot: Dictionary, dt: float) -> void:
	if not is_instance_valid(knot.f) or not is_instance_valid(knot.f.torso):
		_release(knot, "gone")
		return
	var f: Fighter = knot.f
	if not _live(f) or age >= float(knot.end):
		_release(knot, "slipped")
		return
	for thread: Dictionary in knot.threads:
		var anchor := end_of(thread)
		if not Lips.live(thread) or not anchor.is_finite() or not sees(anchor, Lips.place(thread)):
			_release(knot, "slipped")
			return
		if not thread.has("sleeve") and age >= float(knot.check):
			var under := ground(anchor, 0.36)
			if not under.is_finite() or absf(anchor.y - under.y) > 0.14:
				_release(knot, "slipped")
				return
		for spark_: Dictionary in thread.p.spots:
			if spark_.kind == "fire" and spark_.t > 0.0:
				_release(knot, "burned")
				return
	if age >= float(knot.check):
		knot.check = age + 0.12
	var s: Dictionary = knot.threads[0]
	var origin := end_of(s)
	var shift: Vector3 = (f.torso.global_position - origin - knot.rest).slide(UP)
	# Measure translation, never a rotating shoulder or a wand stroke.
	# Allow the spell's own recoil to settle before the spring bites.
	if age < float(knot.born) + float(cfg.settle_s):
		return
	var axis := shift.normalized()
	var away := maxf(0.0, f.torso.linear_velocity.dot(axis))
	var stretch := maxf(0.0, shift.length() - float(cfg.slack_m))
	var force := stretch * float(cfg.stiffness) + (away * float(cfg.damping) if stretch > 0.0 else 0.0)
	knot.force = force
	if force > Tuning.f("combo.wound_root.tear_force"):
		_tear(knot)
		return
	if not f is Creature:
		f.slow(2.5 * dt, float(cfg.slow_k))
	if force <= 0.0:
		return
	var dv := minf(force / maxf(1.0, Knockback.body_mass(f)), float(cfg.max_back_mps2)) * dt
	dv *= clampf(float(home.room.yields(f)), 0.0, 1.0)
	for part: VoxelPart in f.parts:
		if is_instance_valid(part) and not part.severed and not part.missing and not part.freeze:
			part.apply_central_impulse(-axis * dv * part.mass)
	if not told.has("taut"):
		note("taut", f)


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if is_instance_valid(sleeve) and is_instance_valid(source):
		_sleeve = Lips.hand(source, sleeve.global_position)
		if not is_instance_valid(_sleeve):
			_sleeve = sleeve
	super(h, sleeve)


func _watch_hold() -> void:
	if coat <= 0.0 or not is_instance_valid(source) or not source.alive:
		return
	var holder := source.grabbed_by as Fighter
	if not is_instance_valid(holder) or not home.can_hit(holder) or DuelDodge.passing(holder) \
			or (not holder is Creature and friend(holder)):
		return
	var sleeve := Lips.hand(source, holder.torso.global_position)
	if holder.holding is Dictionary and is_instance_valid(holder.holding.get("part")) and holder.holding.part.fighter == source:
		sleeve = holder.holding.part
	if not is_instance_valid(sleeve):
		return
	_sleeve = sleeve
	coat = 0.0
	_razor_reply = coat_grab(holder, sleeve.global_position)
	note("burst_coat", sleeve.global_position)


func _answer_razor() -> void:
	# For a grip use the actual holding hand, even if the opposite fist
	# is nearer the garment. The ordinary return also supports creatures.
	if is_instance_valid(source) and is_instance_valid(_sleeve):
		var holder := source.grabbed_by as Fighter
		if is_instance_valid(holder) and coat_from(holder, _razor_reply) and not holder is Creature \
				and holder.holding is Dictionary and holder.arm.has(holder.holding.get("side", "")):
			var p: VoxelPart = holder.arm[holder.holding.side].fore
			var at := _sleeve.global_position
			_razor_reply = {}
			if is_instance_valid(p) and not friend(holder) and at.distance_to(p.global_position) <= float(cfg.reach_m) and sees(at, p.global_position):
				_slice(holder, p, p.global_position, at.direction_to(p.global_position), 1.0)
				if struck.has(holder.get_instance_id()):
					note("caught", p.part_name)
			return
	super()


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	_watch_hold()
	_fly()
	super(dt)
	for knot: Dictionary in knots.values():
		_strain(knot, dt)


func felt(school: String, at: Vector3, r: float, energy: float, away: Vector3) -> void:
	super(school, at, r, energy, away)
	if school != "life":
		return
	for knot: Dictionary in knots.values():
		for s: Dictionary in knot.threads:
			if Lips.live(s) and Lips.place(s).distance_to(at) <= r and sees(at, Lips.place(s)):
				_release(knot, "healed")
				break


func flame(at: Vector3, r: float) -> void:
	_snip(at, at, r, "burned")


func blade(a: Vector3, b: Vector3, r: float) -> void:
	_snip(a, b, r, "snipped")


func _snip(a: Vector3, b: Vector3, r: float, reason: String) -> void:
	for knot: Dictionary in knots.values():
		for s: Dictionary in knot.threads:
			var foot := end_of(s)
			if not Lips.live(s) or not foot.is_finite():
				continue
			var pair := Geometry3D.get_closest_points_between_segments(a, b, foot, Lips.place(s)) if a != b else PackedVector3Array([a, Geometry3D.get_closest_point_to_segment(a, foot, Lips.place(s))])
			if pair[0].distance_to(pair[1]) <= r + 0.04:
				_release(knot, reason)
				break


func retire() -> void:
	super()
	knots.clear()
	_flights.clear()
	_razor_reply = {}
	stuck.clear()
	posts.clear()
	trap.clear()
	saw.clear()
	fan = Vector3.INF
	hunt = Vector3.INF
	held = -1.0
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE
