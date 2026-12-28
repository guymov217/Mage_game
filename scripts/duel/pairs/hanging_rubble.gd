extends "res://scripts/duel/pairs/tide_clock.gd"
## One clock for every fragment, however many sites the wand traverses.
## On expiry the physical cover becomes swept, falling stone. A cast never
## receives a second damage pool or another control from that handoff.
const Amber := preload("res://scripts/duel/pairs/amber_quarry.gd")
const Rock := preload("res://scripts/duel/pairs/stone_force_art.gd")
var blocks := []
var mantle := []
var deadline := -1.0
var dropped := false
var _fall_hits := {}
var _tail := -1.0


func start() -> void:
	court.solid.contacted.connect(_stopped)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Rock.DARK, Rock.CLAY, Art.HONEY], "sparks":[Art.WHITE, Art.HONEY], "light": Art.HONEY, "shape":"block", "n":15}


func radius() -> float: return float(cfg.bubble_m)
func factor() -> float: return float(cfg.factor)


func _send(d: Vector3, k: float) -> void:
	var quiet := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body("time", budget * k, _contact.bind(k), Amber.flight.bind(quiet), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.kind = "blunt"
		p.can_sever = false


func _channel(dt: float) -> void:
	# Keep the first lane. A sweeping pen must not hit more bodies
	# through a new gap after a rock in the line has stopped the beam.
	if not _beam_cast:
		super(dt)
		if not ray.is_empty():
			_beam_cast = true
	else:
		var jet := stream(dt)
		if jet.is_empty():
			ray.clear()


func burst() -> void:
	var centre := feet_point() + UP * 0.98
	for q: Array in near(centre, float(cfg.burst_m)):
		var d: Vector3 = (q[2].global_position - centre).slide(UP).normalized()
		if d.dot(flat_aim()) >= cos(deg_to_rad(float(cfg.half_deg))):
			_touch(q[0], q[2], skin_at(q[0], centre), d, 1.0)
	var mid := centre + flat_aim() * 1.85
	var side := flat_aim().cross(UP)
	for j in range(-2, 3):
		var at := mid + side * (j * 0.75) - flat_aim() * (j * j * 0.091)
		if sees(centre, at):
			_pocket(at, at)
	cue("stone_burst", mid)


func stations(at: Vector3) -> void:
	for j in 8:
		var q := at + flat_aim().rotated(UP, j * TAU / 8.0) * 2.18
		if sees(at, q):
			_pocket(q, q)


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if dropped or not _allowed(f) or not _live(p) or p.fighter != f or _touched.has(f.get_instance_id()):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, "time"):
		return
	var j := budget * k * Tuning.f("combo.payload_share") * float(cfg.hit_k)
	var h := blow(f, p, at, way, j, "earth")
	if h == null:
		return
	_touched[f.get_instance_id()] = true
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * clampf(sqrt(k * spec.power), 0.61, 1.0))
	var centre := f.torso.global_position if not f is Creature else at
	# The head, not the ankle or the submerged tip, sets the ceiling.
	var high := maxf(centre.y + 1.26, p.global_position.y + p.half_ext.y + 0.64)
	var pocket := super._pocket(centre, centre)
	if not pocket.is_empty():
		_date(pocket)
		_sync(0.0)
	var axis := way.slide(UP).normalized()
	var dv := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if axis.is_zero_approx() else axis, dv, Rock.mark(false), "earth")
	prints.append({"at": h.point, "dir": way, "t": age})
	cue("stone_burst", h.point)
	note("hit", p)
	# The suspended stones freeze where the hit occurred. Nothing
	# follows the head. One can always leave the drop column.
	if spec.form == "bolt" or spec.form == "rune":
		_ceiling(centre, high, spec.form == "rune")
	elif spec.form == "raise":
		_hang(centre, Vector3(centre.x, high, centre.z), 0.49)


func _date(q: Dictionary) -> void:
	if deadline < 0.0:
		deadline = age + float(cfg.window_s)
	q.end = deadline


func _pocket(a: Vector3, b: Vector3) -> Dictionary:
	if dropped or retired:
		return {}
	var q := super(a, b)
	if q.is_empty():
		return {}
	_date(q)
	match spec.form:
		"beam":
			var n := clampi(ceili(a.distance_to(b) / 0.86), 2, int(cfg.stone_cap))
			for i in n:
				var point := a.lerp(b, (i + 0.5) / n)
				_hang(point, point + UP * (0.31 if i % 2 else -0.19), 0.48)
		"wall", "burst":
			_hang(a, a + UP * 0.46, 0.59)
			_hang(a, a - UP * 0.28, 0.58)
		"nova":
			_hang(a, a + UP * 0.31, 0.62)
			if blocks.size() < int(cfg.stone_cap) - 4:
				_hang(a, a - UP * 0.43, 0.55)
		"raise":
			for i in 5:
				_hang(a, a + UP * (i * 0.73) + flat_aim().cross(UP) * (0.09 if i % 2 else -0.09), 0.6)
		"bolt":
			_ceiling(a, a.y + 1.22, false)
	return q


func _ceiling(at: Vector3, height: float, above: bool) -> void:
	var centre := Vector3(at.x, height, at.z)
	_hang(at, centre, 0.56)
	for j in 6:
		var arm := flat_aim().rotated(UP, TAU * j / 6.0)
		var high := above or j % 3 == 0
		var p := centre + arm * 0.89 - UP * (0.13 * (j % 2)) if high else at + arm * 1.02 + UP * (0.44 if j % 2 else -0.12)
		_hang(at, p, 0.49 if high else 0.51)


func _hang(from: Vector3, at: Vector3, size: float) -> void:
	if blocks.size() >= int(cfg.stone_cap) or not at.is_finite() or not sees(from, at):
		return
	for q: Dictionary in blocks:
		if (q.at as Vector3).distance_to(at) < (size + float(q.w)) * 0.55:
			return
	var shape := BoxShape3D.new()
	shape.size = Vector3.ONE * size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.margin = 0.035
	query.collision_mask = MASK | VoxelPart.LAYER_BODY | VoxelPart.LAYER_CORPSE
	query.transform = Transform3D(Basis.IDENTITY, at)
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return
	var body := StaticBody3D.new()
	body.collision_layer = VoxelPart.LAYER_WORLD
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	body.transform = court.global_transform.affine_inverse() * query.transform
	court.add_child(body)
	blocks.append({"at": at, "body": body, "w": size, "i": blocks.size()})
	note("hung", at)


func _stopped(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or dropped or p.form != "bolt" or p.ward_hit or hit.get("curtain", false):
		return
	for q: Dictionary in blocks:
		if is_instance_valid(q.body) and q.body == hit.get("collider"):
			p.state = SolidPieces.GONE
			note("blocked", hit.at)
			cue("rock_knock", hit.at)
			break


func _free(q: Dictionary) -> void:
	blocks.erase(q)
	if is_instance_valid(q.body):
		q.body.collision_layer = 0
		q.body.queue_free()


func _drop_rock(q: Dictionary) -> void:
	_free(q)
	var size := float(q.w)
	var p := court.solid.spawn({"mat":"stone_chunk", "form":"raise", "school":"earth", "cast":cast_id,
		"caster":source, "pos":q.at, "vel":-UP * 1.26, "g":9.81, "leading":"blunt", "kind":"blunt",
		"size_m":size * 0.82, "thick_m":size * 0.79, "mass_kg":0.38, "can_sever":false,
		"on_contact":_landing, "cubes":Amber.ore(size, int(q.i), 0.0, false)})
	if p != null:
		p.hits = p.bounces + 1
		p.set_meta(&"school_trial", true)
		p.set_meta(&"unique_pair", self)
		p.set_meta(&"hanging_chip", true)
		thrown.append(p)


func _landing(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or hit.get("curtain", false) or not hit.get("first", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		return
	var f: Fighter = hit.get("fighter")
	var part: VoxelPart = hit.get("part")
	if not _allowed(f) or not _live(part) or part.fighter != f or _fall_hits.has(f.get_instance_id()):
		return
	var d: Vector3 = hit.dir
	if warded(f, d, hit.at, "earth"):
		return
	var limit := budget * Tuning.f("combo.payload_share")
	var remaining := limit - float(_given.get(f.get_instance_id(), 0.0))
	var h := blow(f, part, hit.at, d, minf(remaining, limit * (1.0 - float(cfg.hit_k))), "earth")
	if h == null:
		return
	_fall_hits[f.get_instance_id()] = true
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * 0.56)
	cue("rock_knock", hit.at)
	note("landed", part)


func _close() -> void:
	if dropped or retired:
		return
	dropped = true
	held = -1.0
	ray.clear()
	sites.clear()
	pockets.clear()
	clockwork.clear()
	clockwork.step(0.0)
	_tail = age + 0.53
	for q: Dictionary in blocks.duplicate():
		_drop_rock(q)
	note("released", age)
	if not thrown.is_empty():
		cue("rock_roll", thrown.back().pos)


func work(dt: float) -> void:
	if deadline > 0.0 and age >= deadline and not dropped and is_instance_valid(source) and source.alive:
		_close()
	super(dt)


func active() -> bool:
	return not blocks.is_empty() or not mantle.is_empty() or age < _tail


func clothe() -> void:
	for i in 6:
		mantle.append({"index": i, "at": _arc(i), "visible": true})
	court.solid.blade_walls.append(self)
	advance(0.0)


func _arc(i: int) -> Vector3:
	return source.torso.global_position + flat_aim().rotated(UP, i * TAU / 6.0) * float(cfg.coat_m)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not _live(p) or h.kind == "burn" or h.momentum() <= 0.0:
		return
	# A hand, blade or bite can still get through a slit. A melee
	# wound identifies no incoming shot and gets no ranged retaliation.
	note("shed", p)
	splash(p.global_position, UP, 6, 1.25, 0.047, Rock.STRATA, 0.63)
	if h.school in ["air", "chaos"]:
		_uncoat()


func _uncoat() -> void:
	mantle.clear()
	coat = 0.0
	if is_instance_valid(court) and is_instance_valid(court.solid):
		court.solid.blade_walls.erase(self)


func crossing(_start: Vector3, _motion: Vector3, _kind: String, _reach := 0.0) -> Dictionary:
	return {}


func cross_piece(p: SolidPieces.Piece, motion: Vector3) -> Dictionary:
	if retired or coat <= 0.0 or p.caster == source or p.ward_hit or p.form != "bolt" or p.state != SolidPieces.FLY:
		return {}
	var best := {}
	for q: Dictionary in mantle:
		if not q.visible:
			continue
		var r := float(cfg.guard_m) * 0.5 + p.radius
		var box := AABB(q.at - Vector3.ONE * r, Vector3.ONE * 2.0 * r)
		var at: Variant = box.intersects_segment(p.pos, p.pos + motion)
		if at == null or not sees(at, q.at):
			continue
		var k := p.pos.distance_to(at) / maxf(0.00001, motion.length())
		if k < float(best.get("fraction", INF)):
			best = {"at": at, "fraction": k, "curtain": self, "block": q}
	return best


func intercept(p: SolidPieces.Piece, cut: Dictionary) -> bool:
	if retired or coat <= 0.0 or not mantle.has(cut.block) or p.state != SolidPieces.FLY:
		return false
	p.pos = cut.at
	p.state = SolidPieces.GONE
	p.outcome = "blocked"
	note("shed", cut.at)
	note("blocked", cut.at)
	cue("rock_knock", cut.at)
	splash(cut.at, UP, 12, 2.36, 0.073, Rock.STRATA, 0.61)
	_uncoat()
	return true


func advance(_dt: float) -> void:
	if mantle.is_empty():
		return
	if coat <= 0.0:
		_uncoat()
		return
	for q: Dictionary in mantle:
		q.at = _arc(int(q.index))
		q.visible = sees(source.torso.global_position, q.at)


func cancel(at: Vector3, r: float, _school: String) -> void:
	if coat > 0.0 and source.torso.global_position.distance_to(at) <= r + float(cfg.coat_m):
		_uncoat()
		note("popped", at)
	if not dropped:
		for q: Dictionary in pockets:
			if closest(q, at).distance_to(at) <= float(q.r) + r:
				note("popped", at)
				_close()
				break


func gust(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in mantle:
		if at.distance_to(q.at) <= r + float(cfg.guard_m) * 0.5:
			_uncoat()
			note("scattered", at)
			break
	for q: Dictionary in blocks.duplicate():
		if at.distance_to(q.at) <= r + float(q.w) * 0.5:
			_free(q)
			splash(q.at, (q.at - at).normalized() + UP * 0.43, 11, 3.4, 0.081, Rock.STRATA, 0.58)
			note("scattered", q.at)
	for p: SolidPieces.Piece in thrown:
		if p.has_meta(&"hanging_chip") and p.in_flight() and at.distance_to(p.pos) <= r + p.radius:
			p.state = SolidPieces.GONE
			splash(p.pos, UP, 9, 3.38, 0.078, Rock.STRATA, 0.53)
			note("scattered", p.pos)


func clear_objects() -> void:
	_uncoat()
	for q: Dictionary in blocks.duplicate():
		_free(q)


func paint(out: Array) -> void:
	var quiet := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	Amber.paint(self, out, quiet)
