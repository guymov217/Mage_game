extends "res://scripts/duel/pairs/glacier_weight.gd"
## Velocity carries a rider *through* the centre. The next turn is a
## consequence of distance from the well and the speed retained on ice.
const Dish := preload("res://scripts/duel/pairs/bowl_floor.gd")
const Pivot := preload("res://scripts/duel/pairs/whiplash_pivot.gd")
const Shard := preload("res://scripts/duel/pairs/bound_ice_art.gd")
var swings := {}
var _last_foot := Vector3.INF
var _watch := 0.0


func start() -> void:
	ice = Dish.new(self, float(cfg.sheet_mps))
	ice.life = float(cfg.span_s)
	ice.grip = float(cfg.grip)
	ice.cap = 690
	super()


func bolt() -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("ice", budget, _arrive, Shard.flight.bind(true, calm), ev.tip, ev.aim_dir, float(cfg.speed_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.mass_kg = float(cfg.body_kg)
		p.kind = "stab"
		p.heat = -1.0
		p.g = 0.0
		p.g_after = 0.0
		p.can_sever = false


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	if hit.get("ward", false) or p.ward_hit:
		p.state = SolidPieces.GONE
		note("ward")
		return
	splash(hit.at, hit.normal, 15, 2.8, 0.066, Facet.COLD, 0.63, 0.86)
	cue("ice_crack", hit.at)
	super(p, hit)


func burst() -> void:
	for i in [0, -1, 1]:
		var a := ground(feet_point() + flat_aim() * float(cfg.ring_m) + flat_aim().cross(UP) * float(cfg.fan_m) * i)
		if a.is_finite() and sees(ev.tip, a + UP * 0.53):
			_point(a, float(cfg.burst_m), 0.76, 0.065 + absi(i) * 0.049)


func wall() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.44):
		_point(a, float(cfg.wall_m), 0.88, float(cfg.arm_s))


func nova() -> void:
	_point(feet_point(), float(cfg.nova_m), 0.82, 0.08)


func _lane(dt: float) -> void:
	jet = stream(dt)
	if jet.is_empty():
		return
	var a := ground(jet.to - jet.dir * 0.09)
	if not a.is_finite():
		return
	if not _sampled:
		_sampled = true
		if is_instance_valid(jet.hit.get("fighter")):
			var f: Fighter = jet.hit.fighter
			if not eligible(f) or warded(f, jet.dir, jet.to, "ice"):
				return
		_point(a, float(cfg.bolt_m), 0.91, 0.06)
	for q: Dictionary in fields:
		var goal: Vector3 = q.at + (a - (q.at as Vector3)).slide(UP).limit_length(float(cfg.guide_m))
		if sees(q.at + UP * 0.37, goal + UP * 0.37):
			q.mid = (q.mid as Vector3).move_toward(goal, dt * 4.1)


func _open(q: Dictionary) -> void:
	# Only the moving Bolt punctures. Landing beside a boot can pull
	# it into the hollow, but never fabricates a second stab. The other
	# endings grow their own points as the bank rises.
	if spec.form != "bolt":
		var origin: Vector3 = q.at + UP * 0.71
		for f: Fighter in others():
			if not eligible(f, q.single) or struck.has(f.get_instance_id()) or flat_gap(f, q.at) > float(q.r):
				continue
			var at := skin_at(f, origin)
			var p := brushes(f, at, 0.54) if f is Creature else f.torso
			if is_instance_valid(p) and absf(at.y - origin.y) <= 1.88 and sees(origin, at) and sees(q.at + UP * 0.16, at):
				_impact(f, p, at, at - origin, q.k, false)
		splash(q.at + UP * 0.14, UP, 14, 2.31, 0.067, Facet.COLD, 0.63, 0.78)
		cue("ice_crack", q.at)
	q.t = age
	q["end"] = age + float(cfg.span_s)
	fields.append(q)
	opened(q)
	note("landed", q.at)


func opened(q: Dictionary) -> void:
	q["mid"] = q.at
	q["dry"] = false
	ice.pour(q.at, float(q.r))
	if spec.form == "wall":
		for a: Vector3 in row(int(cfg.wall_n), float(cfg.half_m)):
			if sees(q.at + UP * 0.44, a + UP * 0.47):
				_plant(a, false, false)
	elif spec.form == "raise":
		_plant(q.at, true, false)
	note("bowl", q.at)


func _inside(f: Fighter, q: Dictionary) -> bool:
	if not eligible(f, q.single) or not mobile(f) or f.holding != null or f.in_air() or Pivot.low(f):
		return false
	if "step" in RuneTrap.takes(f):
		return false
	return flat_gap(f, q.at) <= float(q.r) + 0.18 and absf(f.torso.global_position.y - q.at.y) < 2.18 and sees(q.at + UP * 0.51, f.torso.global_position)


func _join(f: Fighter, q: Dictionary) -> void:
	var id := f.get_instance_id()
	if used.has(id) or not _inside(f, q):
		return
	var span := control(f, minf(float(cfg.swing_s), float(q.end) - age))
	if span <= 0.0:
		return
	var v := Knockback.com_velocity(f).slide(UP).limit_length(float(cfg.mps))
	var across := (f.torso.global_position - (q.mid as Vector3)).slide(UP)
	if across.length() < 0.31:
		v += flat_aim() * 1.74
	var axis := across.normalized() if across.length() > 0.21 else -flat_aim()
	swings[id] = {"f":f, "well":q, "v":v, "until":age + span, "axis":axis, "sign":1, "turns":0, "passed":false}
	note("caught", f)


func refresh(q: Dictionary, _dt: float, read: bool) -> void:
	if read:
		for f: Fighter in others():
			_join(f, q)


func _braced(f: Fighter, v: Vector3) -> bool:
	if v.length_squared() < 0.12:
		return false
	for p: VoxelPart in f.parts:
		if not is_instance_valid(p) or p.missing or p.severed or not p.is_inside_tree():
			continue
		var s := PhysicsServer3D.body_get_direct_state(p.get_rid())
		if s == null:
			continue
		for i in s.get_contact_count():
			var b := s.get_contact_collider_object(i) as CollisionObject3D
			if not is_instance_valid(b) or (b is VoxelPart and b.fighter == f):
				continue
			if not (b.collision_layer & (MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE)):
				continue
			var normal := s.get_contact_local_normal(i).normalized()
			if absf(normal.y) < 0.59 and v.normalized().dot(normal) < -0.23:
				return true
	return false


func _free_one(id: int, why: String) -> void:
	if not swings.has(id):
		return
	swings.erase(id)
	if ice.riders.has(id):
		ice._off(id)
	note(why, id)


func _pass(s: Dictionary) -> void:
	if spec.form != "burst" or s.passed:
		return
	var here: Dictionary = s.well
	var nearest := INF
	var next := {}
	for q: Dictionary in fields:
		if is_same(q, here) or q.dry or not _inside(s.f, q):
			continue
		var dist: float = (q.mid - here.mid).length()
		if dist < nearest:
			nearest = dist
			next = q
	if not next.is_empty():
		s.well = next
		s.passed = true
		s.axis = (here.mid - next.mid).normalized()
		s.sign = 1
		note("passed", s.f)


func _skate(id: int, dt: float, read: bool) -> void:
	var s: Dictionary = swings[id]
	var q: Dictionary = s.well
	if not is_instance_valid(s.f) or age >= float(s.until) or not _inside(s.f, q):
		_free_one(id, "released")
		return
	var f: Fighter = s.f
	var delta := (f.torso.global_position - (q.mid as Vector3)).slide(UP)
	var slick: bool = not q.dry and not ice.under(f).is_empty()
	var speed := minf(float(cfg.mps), Tuning.f("combo.max_push"))
	var goal: Vector3
	if slick:
		var spring := float(cfg.accel) * Tuning.f("combo.payload_share")
		goal = ((s.v as Vector3) * exp(-0.24 * dt) - delta * (dt * spring)).limit_length(speed)
	else:
		# A melted bowl still draws inward but ordinary grip brakes at the centre.
		goal = (-delta * 2.4).limit_length(speed * 0.62)
	if (read and _braced(f, goal)) or not carry(f, goal, float(cfg.drive_mps2), dt):
		_free_one(id, "braced")
		return
	s.v = goal
	if slick and delta.dot(s.axis) * float(s.sign) < -0.067:
		s.sign = -int(s.sign)
		s.turns = int(s.turns) + 1
		note("crossed", s.turns)
		_pass(s)


func after(dt: float) -> void:
	super(dt)
	if coat > 0.0 and age >= _watch:
		var foot := feet_point()
		if _last_foot.distance_to(foot) >= float(cfg.coat_step):
			_last_foot = foot
			ice.pour(foot, 0.62)
	var read := age >= _watch
	if read:
		_watch = age + float(cfg.read_s)
	for id: int in swings.keys():
		_skate(id, dt, read)


func closed(q: Dictionary) -> void:
	for id: int in swings.keys():
		if is_same(swings[id].well, q):
			_free_one(id, "released")
	if fields.is_empty():
		ice.let_go()


func ice_points() -> Array:
	var out := []
	for q: Dictionary in fields:
		if not q.dry:
			out.append(q.mid)
	return out


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or school != "levitation":
		return
	for f: Fighter in others():
		if eligible(f) and brushes(f, at, r) != null and sees(at, skin_at(f, at)):
			used[f.get_instance_id()] = true
			_free_one(f.get_instance_id(), "lifted")


func flame(at: Vector3, r: float) -> void:
	if retired:
		return
	super(at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) < r + p.radius and sees(at, p.pos):
			p.state = SolidPieces.GONE
			note("thawed_flight", p.id)
			cue("steam_hiss", p.pos)
	melt(at, r)
	for q: Dictionary in fields:
		if not q.dry and at.distance_to(q.mid) <= r + 0.44:
			q.dry = true
			ice.melt(q.at, float(q.radius) + 0.31)
			if fields.all(func(field): return field.dry):
				ice.let_go()
			for id: int in swings:
				if is_same(swings[id].well, q) and ice.riders.has(id):
					ice._off(id)
			note("ordinary", q.mid)


func retire() -> void:
	if not retired:
		super()
		ice.let_go()
