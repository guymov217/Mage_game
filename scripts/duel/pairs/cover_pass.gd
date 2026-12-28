extends "res://scripts/duel/pairs/razor.gd"
## A real first collision, a measured far face on the same stationary
## solid, one smaller outgoing edge. No target lookup through the wall.
const Lip := preload("res://scripts/duel/pairs/portal_lip.gd")
const Edge := preload("res://scripts/duel/pairs/weight_edge.gd")
var seams_out := []
var _far_posts := []
var _turning := false
var _walked := false
var _through_rune := false
var _crossed_n := 0
var _saw_after := 0.0


func _drawing() -> Callable:
	return Edge.flying


func _impact_colors() -> Array:
	return [Edge.GILT, Lip.JADE, Edge.PEARL]


func _flash() -> Dictionary:
	return Edge.print_of()


func release_look() -> Dictionary:
	return Edge.look()


func _smaller() -> int:
	return maxi(0, int(spec.size_class) - 1)


func by_size(key: String) -> float:
	if (_turning or _through_rune) and key in ["depth", "half_m"]:
		return float(cfg[key][_smaller()])
	return super(key)


func _power() -> float:
	if int(spec.size_class) == 0:
		return float(cfg.small_k)
	var sizes := Tuning.arr("spell.size_radius")
	return minf(0.84, float(sizes[_smaller()]) / float(sizes[spec.size_class]))


func _prepare(h: HitEvent) -> void:
	if not _turning and not _through_rune:
		return
	h.can_sever = false
	h.set_meta(&"cover_exit", true)
	if _smaller() == 0 or spec.form in ["rune", "wall", "raise", "imbue"]:
		h.set_meta(&"bone_safe", true)


## Target selectors use the same live owner check as a physical edge.
## Direct collisions do not use others(). A new owner while the blade
## is in flight must protect the struck body at the instant of contact.
func _cuttable(f: Fighter) -> bool:
	if not is_instance_valid(source) or not is_instance_valid(f) or DuelDodge.passing(f):
		return false
	return not _allied_summon(f) if f is Creature else not friend(f)


func others() -> Array:
	var bodies: Array = super()
	return bodies.filter(_cuttable)


func _slice(f: Fighter, p: VoxelPart, at: Vector3, way: Vector3, k: float, turn := 0.0) -> void:
	if not _cuttable(f) or not is_instance_valid(p) or p.fighter != f:
		return
	if SpellHits.turned_by_ice(p, "cut", "blades"):
		return
	var before := left_for(f)
	super(f, p, at, way, k * (_power() if _through_rune else 1.0), turn)
	if left_for(f) < before:
		note("pressure", f.get_instance_id())
		if _turning or _through_rune:
			note("through", p)
		if spec.form == "imbue":
			note("returned", f.get_instance_id())


func _snag(h: HitEvent, sleeve: VoxelPart) -> void:
	if not retired and coat > 0.0 and is_instance_valid(sleeve):
		note("shed")
	super(h, sleeve)


func _faces(at: Vector3, d: Vector3, body: Object) -> Dictionary:
	if not is_instance_valid(body) or not body is StaticBody3D or body.is_queued_for_deletion() or d.is_zero_approx():
		return {}
	if absf(d.y) > 0.88 or int(Tuning.value("lab.snatch").pass_limit) < 1:
		return {}
	d = d.normalized()
	var ray := get_world_3d().direct_space_state
	var start_at := at - d * 0.16
	var cap := Tuning.f("combo.cover_pass.max_m")
	var query := PhysicsRayQueryParameters3D.create(start_at, at + d * 0.23, MASK)
	query.hit_from_inside = true
	var a := ray.intersect_ray(query)
	if a.is_empty() or a.collider != body or absf(a.normal.y) > 0.76 or a.normal.dot(d) >= -0.18:
		return {}
	var edge: Vector3 = a.position
	query.from = edge + d * (cap + 0.038)
	query.to = edge - d * 0.016
	var b := ray.intersect_ray(query)
	if b.is_empty() or b.collider != body or a.shape != b.shape or b.normal.dot(d) <= 0.18:
		return {}
	var far: Vector3 = b.position
	var dist := edge.distance_to(far)
	if dist > cap or dist <= 0.034:
		return {}
	var exit := far + d * 0.18
	var from := far + d * 0.018
	if not sees(from, exit + d * 0.048):
		return {}
	return {"at":edge - d * 0.04, "exit":exit, "face":far, "d":d, "body":body, "m":dist, "opens":age + float(cfg.gate_s), "spent":false}


func _gate(hit: Dictionary, d: Vector3, k: float, turn: float, channel: String) -> bool:
	if retired or _crossed_n >= int(cfg.shot_n) or not hit.has("collider"):
		return false
	var q := _faces(hit.at, d, hit.collider)
	if q.is_empty():
		return false
	q["k"] = k * _power()
	q["turn"] = turn
	q["channel"] = channel
	q["end"] = float(q.opens) + 0.32
	seams_out.append(q)
	_crossed_n += 1
	note("slit", q.at)
	cue("charge_hum_rise", q.at)
	return true


func _meets(p: SolidPieces.Piece, hit: Dictionary, k: float, turn: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	var spent := p.has_meta(&"passed_stone")
	if not spent and not p.ward_hit and not hit.get("body", false) and not p.has_meta(&"blunted"):
		var paid := minf(k, p.mass_kg * float(hit.speed) / maxf(0.001, budget))
		if _gate(hit, hit.dir, paid, turn, "edge"):
			seams_out.back()["range_from"] = p.get_meta(&"range_from", p.pos)
			p.state = SolidPieces.GONE
			return
	_turning = spent
	super(p, hit, k, turn)
	_turning = false


func _reopen(q: Dictionary) -> void:
	q.spent = true
	if not is_instance_valid(q.body) or (q.channel == "saw" and held < 0.0):
		return
	var checked := _faces(q.at, q.d, q.body)
	if checked.is_empty() or checked.exit.distance_to(q.exit) > 0.047:
		note("closed", q.at)
		return
	var from: Vector3 = q.exit
	var d: Vector3 = q.d
	if q.channel == "post":
		var far := ground(from)
		if far.is_finite():
			_far_posts.append(far)
			note("double_post", far)
		return
	if q.channel == "rune":
		var at := ground(from + d * 0.18)
		if at.is_finite():
			set_trap(at, spec.radius_m)
			_through_rune = true
			note("trap_beyond", at)
		return
	cue("stone_whistle", from)
	if q.channel == "saw":
		var reach := maxf(0.0, float(cfg.beam_m) - ev.tip.distance_to(from))
		var hit := SpellPhysics.beam_contact(from, from + d * reach, source)
		q["tip"] = from + d * reach
		if not hit.is_empty() and from.distance_to(hit.at) <= reach:
			q.tip = hit.at
			if is_instance_valid(hit.get("fighter")):
				_turning = true
				_slice(hit.fighter, hit.part, hit.at, d, q.k, q.turn)
				_turning = false
		return
	var p := throw_body("blades", budget * float(q.k), _meets.bind(q.k, q.turn), Edge.flying.bind(q.turn, float(cfg.half_m[_smaller()])), from, d, float(cfg.strike_mps))
	if p != null:
		p.hits = 1
		p.kind = "cut"
		p.can_sever = false
		p.set_meta(&"passed_stone", true)
		p.set_meta(&"range_from", q.get("range_from", from))
		note("smaller", p.id)


func _ray_gate(a: Vector3, b: Vector3, k: float, channel: String) -> bool:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, MASK))
	if hit.is_empty():
		return false
	return _gate({"at":hit.position, "collider":hit.collider}, a.direction_to(b), k, PI / 6.0, channel)


func _prop(b: Breakable, at: Vector3, way: Vector3, k: float, swept := false) -> void:
	if spec.form == "beam" and not saw.is_empty():
		if age < _saw_after:
			return
		if _gate(saw.hit, way, k, 0.43 * sin(age * 13.0), "saw"):
			_saw_after = age + float(cfg.beat_s) * 0.85
			return
	super(b, at, way, k, swept)


func _curtain() -> void:
	if age < float(cfg.arm_s):
		return
	if not _walked:
		_walked = true
		for foot: Vector3 in posts:
			var c := foot + UP * 0.96
			if _crossed_n < int(cfg.post_n):
				_ray_gate(c - flat_aim() * 0.61, c + flat_aim() * 0.92, 0.94, "post")
	super()
	for base: Vector3 in _far_posts:
		for f: Fighter in others():
			if struck.has(f.get_instance_id()) or flat_gap(f, base) > float(cfg.wall_half_m) + 0.21:
				continue
			var a := base + UP * 0.93
			var p := brushes(f, a, 0.84) if f is Creature else f.torso
			if is_instance_valid(p) and sees(a, p.global_position):
				_turning = true
				_slice(f, p, p.global_position, flat_aim(), _power())
				_turning = false


func _ring() -> void:
	var u := minf(1.0, age / float(cfg.ring_s))
	if u >= 0.97 and not _walked:
		_walked = true
		for i in 12:
			var d := flat_aim().rotated(UP, TAU * i / 12.0)
			_ray_gate(fan, fan + d * spec.radius_m, 0.73, "ring")
	super()


func rune() -> void:
	var a := ev.tip
	var d := a.direction_to(ev.lock_point)
	if not _ray_gate(a, ev.lock_point + d * 0.27, 1.0, "rune"):
		super()


func _hunt() -> void:
	var a := hunt + UP * float(cfg.rise_m)
	var reach := float(cfg.hunt_m)
	var target := Vector3.INF
	for f: Fighter in others():
		var p := skin_at(f, a)
		if a.distance_to(p) >= reach:
			continue
		var ray := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, p, MASK))
		if ray.is_empty() or not _faces(ray.position, a.direction_to(p), ray.collider).is_empty():
			reach = a.distance_to(p)
			target = p
	if target.is_finite():
		_send(a, a.direction_to(target), 1.0, PI / 6.0, float(cfg.hunt_mps))
		note("hunted", target)
		cue("stone_whistle", a)
		hunt = Vector3.INF


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		_razor_reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	super(dt)
	if posts.is_empty():
		_far_posts.clear()
	for q: Dictionary in seams_out.duplicate():
		if age >= float(q.end):
			seams_out.erase(q)
		elif not q.spent and age >= float(q.opens):
			_reopen(q)


func arcane(at: Vector3, r: float) -> void:
	if retired:
		return
	for q: Dictionary in seams_out.duplicate():
		if not q.spent and minf(q.at.distance_to(at), q.exit.distance_to(at)) < r + 0.33:
			seams_out.erase(q)
			note("sealed", q.at)
			cue("brand_clang", q.at)
			splash(q.at, -q.d, 11, 2.18, 0.044, Edge.PALE, 0.96)


func busy() -> bool:
	return super() or not seams_out.is_empty()


func retire() -> void:
	super()
	seams_out.clear()
	_far_posts.clear()
	_razor_reply.clear()
	held = -1.0
	hunt = Vector3.INF
	fan = Vector3.INF
	coat = 0.0
	stuck.clear()
	posts.clear()
	saw.clear()
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func hazard(at: Vector3) -> Vector3:
	for foot: Vector3 in _far_posts:
		if near_flat(foot, at, float(cfg.wall_half_m) + 0.21):
			return foot
	return super(at)


func glows() -> Array:
	var out := super()
	for light: Dictionary in out:
		light.c = Lip.JADE
	if not seams_out.is_empty():
		out.append({"at":seams_out[0].exit, "r":1.27, "e":1.46, "c":Lip.JADE})
	return out


func paint(out: Array) -> void:
	Art.paint(self, out, false)
	for q: Dictionary in seams_out:
		var u := 1.0 if q.spent else clampf(1.0 - (float(q.opens) - age) / float(cfg.gate_s), 0.0, 1.0)
		Lip.lip(out, q.at, -q.d, 0.37, -age, u)
		Lip.lip(out, q.face + q.d * 0.06, q.d, 0.31, age, u)
		if q.has("tip"):
			for i in 42:
				var p: Vector3 = q.exit.lerp(q.tip, fposmod(i / 42.0 + 1.83 * age, 1.0))
				out.append(VoxelShape.cube(p, 0.07, Edge.PEARL, 1.27))
	var ready := clampf(age / float(cfg.arm_s), 0.0, 1.0)
	for p: Vector3 in posts + _far_posts:
		Lip.lip(out, p + UP * 0.054, UP, 0.25, age, ready)
		for j in 3:
			var side := flat_aim().cross(UP).rotated(UP, j + age * 2.4)
			Edge.edge(out, p + UP * ((0.36 + j * 0.54) * ready), flat_aim(), side, 0.14 + 0.13 * ready, age)
