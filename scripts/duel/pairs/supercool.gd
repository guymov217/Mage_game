extends "res://scripts/duel/pairs/tide_clock.gd"
## Time first. The bubble chills on contact, but takes a single snapshot
## of what is STILL wet at collapse. A dry rival can walk straight out.
const Delay := preload("res://scripts/duel/pairs/liquid_delay.gd")
const Salt := preload("res://scripts/duel/pairs/salt_ground.gd")
const Frost := preload("res://scripts/duel/pairs/frost_dial.gd")
const Water := preload("res://scripts/duel/pairs/snap_frost.gd")
var deadline := -1.0
var snapped := false
var shine := -1.0
var crystals := []
var shirts := []
var column: StaticBody3D
var anchor := Vector3.INF
var _reply := {}
var _sleeve: VoxelPart


func start() -> void:
	add_to_group(Delay.GROUP)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Frost.GOLD, Frost.DEEP], "light": Art.HONEY, "sparks":[Art.WHITE, Art.BLUE], "shape":"scale", "n":13}


func radius() -> float: return float(cfg.bubble_m)
func factor() -> float: return float(cfg.factor)


func _send(d: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("time", budget * k, _contact.bind(k), Frost.carrier.bind(false, calm, false), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.kind = "blunt"
		p.can_sever = false
		p.g = 0.0
		# At touching distance the moving wand may already protrude
		# into a body. Sweep the same shot from the clear part of its
		# last hand span. Do not turn the shot or bypass cover or Ward.
		for f: Fighter in others():
			if brushes(f, ev.tip, p.radius) == null:
				continue
			var arm := casting_arm()
			if not is_instance_valid(arm):
				break
			var reach := clampf((ev.tip - arm.global_position).dot(d), 0.0, 0.65)
			var start := ev.tip - d * reach
			if sees(start, ev.tip):
				p.pos = start
				p.prev = start
			break


func _pocket(a: Vector3, b: Vector3) -> Dictionary:
	if snapped or retired:
		return {}
	var q := super(a, b)
	if not q.is_empty():
		if deadline < 0.0:
			deadline = age + float(cfg.window_s)
		q.end = deadline
	return q


func stations(at: Vector3) -> void:
	for i in 8:
		var a := at + flat_aim().rotated(UP, TAU * i / 8.0) * 1.94
		if sees(at, a):
			_pocket(a, a)
	_sync(0.0)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if snapped or not _allowed(f) or not _live(p) or p.fighter != f or _touched.has(f.get_instance_id()):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, "time"):
		return
	_touched[f.get_instance_id()] = true
	var cold := Tuning.f("combo.payload_share")
	var j := budget * k * (float(cfg.hit_k) + (1.0 - float(cfg.hit_k)) * cold)
	var h := blow(f, p, at, way, j, "ice", "stab")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"wsz", 0.58)
	h.set_meta(&"depth_k", cold)
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.65, 1.0))
	# SpellHits' heat < 0 would immediately lock a limb. Apply cold as
	# matter instead. The shared hour field owns the only control.
	if is_instance_valid(Matter.current):
		Matter.current.add_part(p, "cold", cold * clampf(spec.power * k, 0.18, 1.0))
	var centre := f.torso.global_position if not f is Creature else at
	var floor_ := ground(centre, float(cfg.bubble_m) + 0.28)
	var base := floor_ + UP * 0.42 if floor_.is_finite() and sees(centre, floor_ + UP * 0.11) else centre
	_pocket(centre, base)
	_sync(0.0)
	var axis := way.slide(UP).normalized()
	var dv := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if axis.is_zero_approx() else axis, dv, Frost.pay(), "ice")
	cue("impact_ice_body", at)
	note("hit", p)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not _live(p) or h.school == "chaos" or h.kind == "burn":
		return
	note("shed", p)
	splash(p.global_position, UP, 9, 1.76, 0.042, Frost.BLUE, 0.43)
	if h.has_meta(&"attacking_creature") and _reply.is_empty():
		_reply = coat_hit(h, p.global_position)


func _grab() -> void:
	if coat <= 0.0 or snapped or deadline > 0.0:
		return
	if is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_reply = coat_grab(source.grabbed_by, source.torso.global_position)
	if _reply.is_empty():
		return
	var answer_ := _reply
	_reply = {}
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f, answer_):
			continue
		var p: VoxelPart
		if f is Creature:
			p = brushes(f, answer_.at, float(cfg.coat_m))
		elif source.grabbed_by == f and f.holding is Dictionary and f.arm.has(f.holding.get("side", "")):
			p = f.arm[f.holding.side].fore
		if not _live(p) or not sees(answer_.at, p.global_position) or p.global_position.distance_to(answer_.at) > float(cfg.coat_m):
			return
		_sleeve = p
		coat = 0.0
		note("seized", p)
		_touch(f, p, p.global_position, p.global_position - answer_.at, 0.65)
		return


func holds_water(at: Vector3) -> bool:
	return not retired and not snapped and contains_liquid(at, 1.0)


func contains_liquid(at: Vector3, fraction: float) -> bool:
	for q: Dictionary in pockets:
		var mid := closest(q, at)
		if at.distance_squared_to(mid) <= pow(float(q.r) * fraction, 2) and sees(mid, at + UP * 0.028):
			return true
	return false


func work(dt: float) -> void:
	if retired or not is_instance_valid(source) or not source.alive:
		if not retired:
			retire()
		return
	if not snapped and deadline >= 0.0 and age >= deadline:
		_close(1.0)
	_grab()
	super(dt)


func _close(fraction: float) -> void:
	if snapped or retired or pockets.is_empty():
		return
	snapped = true
	shine = age + 0.54
	if is_in_group(Delay.GROUP):
		remove_from_group(Delay.GROUP)
	held = -1.0
	ray.clear()
	trap.clear()
	sites.clear()
	coat = 0.0
	clockwork.clear()
	clockwork.step(0.0)
	# Freeze a snapshot together. No wetness recorded a second ago is
	# enough. A clear floor and a dry sleeve remain unchanged.
	Water.freeze_people(self, fraction, _sleeve if is_instance_valid(_sleeve) else null)
	Water.freeze_floor(self, fraction)
	Water.hail(self, fraction)
	if spec.form == "raise" and ice != null and not ice.cells.is_empty():
		_raise_column(ice.middle())
	for q: Dictionary in pockets:
		if crystals.size() < 12:
			crystals.append(q.a)
		splash(q.a, UP, 7, 1.68, 0.059, Frost.BLUE, 0.73)
	cue("ice_crack", pockets[0].a)
	note("snap", fraction)
	pockets.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _raise_column(foot: Vector3) -> void:
	if not foot.is_finite() or Salt.here(self, foot) or not ice.has(foot):
		return
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * float(cfg.core_m)
	shape.size.y = 2.44
	var tr := Transform3D(Basis.IDENTITY, foot + UP * 1.27)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = tr
	query.collision_mask = MASK | VoxelPart.LAYER_BODY
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return
	column = StaticBody3D.new()
	column.collision_layer = VoxelPart.LAYER_WORLD
	column.collision_mask = 0
	var collider := CollisionShape3D.new()
	collider.shape = shape
	column.add_child(collider)
	court.add_child(column)
	column.global_transform = tr
	anchor = foot
	note("column", foot)


func advance(_dt: float) -> void:
	if is_instance_valid(column) and (ice == null or not ice.has(anchor) or Salt.here(self, anchor)):
		_drop_column()


func _drop_column() -> void:
	if is_instance_valid(column):
		column.collision_layer = 0
		column.queue_free()
	column = null
	anchor = Vector3.INF


func active() -> bool:
	return is_instance_valid(column) or age < shine or not _reply.is_empty()


func cancel(at: Vector3, r: float, _school: String) -> void:
	if coat > 0.0 and source.torso.global_position.distance_to(at) < r + 0.63:
		coat = 0.0
		_reply.clear()
	if snapped:
		return
	for q: Dictionary in pockets:
		if at.distance_to(closest(q, at)) <= float(q.r) + r:
			note("popped", at)
			_close(float(cfg.frag_k))
			return


func flame(at: Vector3, r: float) -> void:
	if not snapped or retired:
		return
	melt(at, r)
	Water.thaw(self, at, r)
	if is_instance_valid(column) and Geometry3D.get_closest_point_to_segment(at, anchor, anchor + UP * 2.44).distance_to(at) <= r + 0.32:
		_drop_column()
		note("melted", at)


func clear_objects() -> void:
	if is_in_group(Delay.GROUP):
		remove_from_group(Delay.GROUP)
	if ice != null:
		ice.let_go()
		ice.pours.clear()
	_drop_column()
	_reply.clear()
	shine = -1.0


func paint(out: Array) -> void:
	Frost.cooling(self, out)
