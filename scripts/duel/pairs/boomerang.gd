extends "res://scripts/duel/pairs/pair_forms.gd"
## One throw owns a straight line. Its rewind re-tests the returning front against
## current geometry. Neither the old target nor its hit packet is replayed.

const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const Echo := preload("res://scripts/duel/pairs/return_art.gd")
const LOADED := &"boomerang_ammo"

var flights := []
var slots := []
var echo_hits := []
var loaded_item := {}
var reply := {}
var beam_path := {}
var post_at := Vector3.INF
var _next_launch := 0.0
var _rounds := 0
var _serial := 0
var _expiry := 0.0
var _replay := true


func start() -> void:
	lasting = true
	super()


func release_look() -> Dictionary:
	return {"chunks": Echo.DARK, "sparks": Echo.GOLD, "light": Echo.DARK[1], "shape": "block", "n": 11}


func _rival(f: Fighter) -> bool:
	if not is_instance_valid(f) or not f.alive or not is_instance_valid(f.torso) or not home.can_hit(f) or f == source:
		return false
	if DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return int((f as Creature).memory.get("summoner", -1)) != source.slot
	return not friend(f)


func _forget() -> void:
	if is_instance_valid(source) and source.get_meta(LOADED, 0) == get_instance_id():
		source.remove_meta(LOADED)


func _drop_ready() -> void:
	if not loaded_item.is_empty():
		Cargo.drop(self, loaded_item, Vector3.DOWN)
		loaded_item = {}
		_forget()


func pass_ammo(other: Node) -> Dictionary:
	if retired or loaded_item.is_empty() or other.source != source or not Cargo.live(self, loaded_item):
		return {}
	_forget()
	var item := loaded_item
	loaded_item = {}
	item.body.set_meta(Cargo.TAG, other.get_instance_id())
	item.born = other.age
	return item


func _grip(a: Vector3, dir: Vector3, take_kept: bool) -> Dictionary:
	if take_kept and source.has_meta(LOADED):
		var owner := instance_from_id(int(source.get_meta(LOADED)))
		if is_instance_valid(owner) and owner.has_method(&"pass_ammo"):
			var caught: Dictionary = owner.pass_ammo(self)
			if not caught.is_empty():
				if Cargo.move(self, caught, a):
					note("reused", caught.body.get_instance_id())
					return caught
				Cargo.drop(self, caught, Vector3.DOWN)
	var best := INF
	var found: Breakable.Piece
	for b: Node in get_tree().get_nodes_in_group(&"ammo"):
		if not Cargo.available(self, b):
			continue
		var spot := (b as Node3D).global_position
		var distance := a.distance_to(spot)
		var axis := (spot - a).dot(dir)
		if distance > Tuning.f("telekinesis.reach") or axis < -0.61:
			continue
		var rating := distance + (spot - a).slide(dir).length() * 2.31
		if rating < best and Cargo.clear(self, a, spot, b):
			best = rating
			found = b
	if is_instance_valid(found):
		var e := Cargo.adopt(self, found)
		if not e.is_empty():
			if Cargo.move(self, e, a):
				note("gripped", found.get_instance_id())
				return e
			Cargo.drop(self, e, e.v)
	return {}


func _keep(e: Dictionary) -> void:
	if e.is_empty() or not Cargo.live(self, e):
		return
	var arm := casting_arm()
	if arm == null or arm.global_position.distance_to(e.where) > float(cfg.catch_m) or not Cargo.move(self, e, arm.global_position + UP * 0.18):
		Cargo.drop(self, e, Vector3.DOWN)
		return
	if source.has_meta(LOADED):
		Cargo.drop(self, e, Vector3.DOWN)
		return
	loaded_item = e
	source.set_meta(LOADED, get_instance_id())
	_expiry = age + float(cfg.pocket_s)
	note("rearmed", e.body.get_instance_id())


func _throw(a: Vector3, d: Vector3, far: float, share_: float, direct := true, owner := 0) -> void:
	if not a.is_finite() or d.length_squared() < 0.001:
		return
	d = d.normalized()
	var item := _grip(a, d, spec.form not in ["rune", "wall", "raise"])
	var weight := 0.62 if item.is_empty() else clampf(0.57 + sqrt(float(item.mass)) * 0.37, 0.62, 1.0)
	var strike_j := maxf(Tuning.f("combo.min_body_impact"), budget * share_ * weight / (1.0 + Tuning.f("combo.payload_share")))
	_serial += 1
	var q := {"id": _serial, "origin": a, "at": a, "dir": d, "stage": "out", "item": item, "owner": owner,
		"far": far, "budget": strike_j, "start": age, "last": 0, "touched": {}, "piece": null, "foot": Vector3.INF}
	flights.append(q)
	if direct:
		var p := throw_body("telekinesis", strike_j, _landed, Echo.flight, a, d, float(cfg.flight_mps))
		if p != null:
			p.hits = p.bounces + 1
			p.g = 0.0
			p.g_after = 0.0
			p.can_sever = false
			p.kind = "blunt"
			q.piece = p
	cue("hand_out", a)
	note("thrown", _serial)


func bolt() -> void:
	_throw(ev.tip, ev.aim_dir, float(cfg.travel_m), 1.0)


func burst() -> void:
	for i: int in [0, -1, 1]:
		_throw(ev.tip, ev.aim_dir.rotated(UP, deg_to_rad(float(cfg.burst_deg)) * i), float(cfg.ring_m) * 1.26, 1.0 / 3.0)


func nova() -> void:
	var a := source.torso.global_position
	var aims := near(a, float(cfg.ring_m)).filter(func(q): return _rival(q[0]))
	aims.sort_custom(func(x, y): return x[1] < y[1])
	for i in 3:
		var d := flat_aim().rotated(UP, TAU * i / 3.0)
		if i < aims.size():
			d = a.direction_to(aims[i][2].global_position)
		_throw(a + d * 0.27, d, float(cfg.ring_m), 1.0 / 3.0)


func beam() -> void:
	super()
	_throw(ev.tip, ev.aim_dir, float(cfg.beam_m), 0.55)
	_rounds = 1


func wall() -> void:
	for p: Vector3 in row(5, 1.91):
		if sees(ev.tip, p + UP * 0.95):
			slots.append(p + UP * 0.95)
	_next_launch = float(cfg.arm_s)


func raise() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.89):
		post_at = a + UP * 0.89
	_next_launch = float(cfg.rise_s)


func rune() -> void:
	var a := spot_ahead()
	if a.is_finite() and sees(ev.tip, a + UP * 0.21):
		set_trap(a, spec.radius_m)
		cue("rune_carve", a)


func imbue() -> void:
	set_coat(_shed)
	cue("hand_close", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed")
	if h.school != "arcane":
		reply = coat_hit(h, p.global_position)
	if h.school == "chaos":
		_replay = false


func _counter() -> void:
	var data := reply
	reply = {}
	var a: Vector3 = data.at
	for f: Fighter in others():
		if not _rival(f) or not coat_from(f, data):
			continue
		var p := brushes(f, a, float(cfg.reach_m)) if f is Creature else f.torso
		if is_instance_valid(p):
			var b := p.to_global(p.to_local(a).clamp(-p.half_ext, p.half_ext))
			if sees(a, b) and a.distance_to(b) <= float(cfg.reach_m):
				var d := a.direction_to(p.global_position)
				_throw(a - d * 0.086, d, float(cfg.reach_m) + 0.1, 1.0, false, f.get_instance_id())
		break


func _spring() -> void:
	var f := sprung(true)
	if not _rival(f):
		return
	var at: Vector3 = trap.at + UP * 0.08
	var b := skin_at(f, at)
	if not sees(at, b):
		return
	trap.clear()
	var d := at.direction_to(b + UP * 0.28)
	_throw(at, d if not d.is_zero_approx() else UP, maxf(1.51, at.distance_to(b) + 0.4), 1.0, false)


func _station() -> void:
	if age >= maxf(2.84, spec.duration_s) or _rounds >= 3:
		slots.clear()
		post_at = Vector3.INF
		return
	if age < _next_launch or not flights.is_empty():
		return
	var found := {}
	var pillar := post_at.is_finite()
	var best := float(cfg.rise_m) if pillar else 0.78
	var spots := [post_at] if pillar else slots
	for a: Vector3 in spots:
		for f: Fighter in others():
			if not _rival(f):
				continue
			var target := skin_at(f, a)
			var dist := a.distance_to(target)
			if dist <= best and sees(a, target):
				found = {"at": a, "target": target}
				best = dist
	if found.is_empty():
		return
	var a: Vector3 = found.at
	var d := a.direction_to(found.target)
	if d.is_zero_approx():
		d = flat_aim()
	_throw(a, d, 1.0 if not pillar else float(cfg.rise_m), 0.77, false)
	_rounds += 1
	_next_launch = age + float(cfg.lap_s)


func _impact(q: Dictionary, f: Fighter, part: VoxelPart, at: Vector3, back: bool) -> bool:
	if not _rival(f) or not is_instance_valid(part) or part.severed or part.missing:
		return false
	var id := f.get_instance_id()
	if int(q.owner) != 0 and id != int(q.owner):
		return false
	var d: Vector3 = -q.dir if back else q.dir
	if back:
		if q.touched.has(id):
			return false
		if id == int(q.last) and spec.form != "rune" and ((q.foot as Vector3) - f.torso.global_position).dot(q.dir) < 0.17:
			return false
		q.touched[id] = true
	if warded(f, d, at, "telekinesis"):
		_drop(q)
		return true
	var j := float(q.budget) * (Tuning.f("combo.payload_share") if back else 1.0)
	var fresh := not struck.has(id)
	var h := blow(f, part, at, d, j, "telekinesis")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	# Grip the object. The victim only ever takes a blunt impulse.
	h.set_meta(&"mark_motion", "time")
	eats(h, float(cfg.bruise_m) * (0.65 if back else 1.0) * clampf(sqrt(spec.power), 0.53, 1.0))
	if fresh:
		var dv := float(cfg.push_mps) * clampf(sqrt(spec.power), 0.64, 1.0) * (0.64 if back else 1.0)
		pay_off(f, d, dv / maxf(0.1, Tuning.f("knockback.gain_hit")), Echo.imprint(), "time")
		note("pressure", id)
		if spec.form == "imbue":
			note("returned", id)
	else:
		Knockback.push_only(f, minf(j, Knockback.body_mass(f) * 0.96), d, at, "time")
	if back:
		note("crossed", id)
	else:
		q.last = id
		q.foot = f.torso.global_position
	echo_hits.append({"at": h.point, "d": d, "t": age})
	cue("hand_close", at)
	return true


func _stop_piece(q: Dictionary) -> void:
	var p: SolidPieces.Piece = q.piece
	if p != null and p.caster == source and not p.has_meta(&"catcher_hold"):
		p.state = SolidPieces.GONE
	q.piece = null


func _drop(q: Dictionary) -> void:
	_stop_piece(q)
	if not q.item.is_empty():
		Cargo.drop(self, q.item, Vector3.DOWN * 0.78)
	q.stage = "spent"
	flights.erase(q)


func _carry(q: Dictionary, at: Vector3) -> bool:
	if not q.item.is_empty() and not Cargo.move(self, q.item, at):
		_drop(q)
		return false
	q.at = at
	return true


func _wait(q: Dictionary) -> void:
	if q.stage != "out":
		return
	_stop_piece(q)
	if not _replay:
		_drop(q)
		return
	q.stage = "wait"
	q.open = age + Tuning.f("combo.time.replay_s")
	note("rest", q.at)


func _landed(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false):
		return
	for q: Dictionary in flights:
		if q.piece != p:
			continue
		if hit.get("ward", false) or p.ward_hit:
			note("ward")
			_drop(q)
			return
		if hit.get("curtain", false) or p.caster != source:
			_drop(q)
			return
		var distance := clampf(((hit.at as Vector3) - q.origin).dot(q.dir), 0.0, float(q.far))
		if not _carry(q, q.origin + q.dir * maxf(0.0, distance - 0.064)):
			return
		if hit.get("body", false):
			_impact(q, hit.fighter, hit.part, hit.at, false)
		_wait(q)
		return


func _outbound(q: Dictionary, dt: float) -> void:
	var p: SolidPieces.Piece = q.piece
	if p == null:
		_sweep(q, dt, false)
		return
	if p.has_meta(&"catcher_hold"):
		_drop(q)
		return
	if not p.in_flight() or p.caster != source or age - float(q.start) > 2.73:
		_drop(q)
		return
	if p.state == SolidPieces.WAIT_WARD:
		return
	var along := ((p.pos - q.origin) as Vector3).dot(q.dir)
	var line: Vector3 = q.origin + q.dir * clampf(along, 0.0, float(q.far))
	if line.distance_to(p.pos) > 0.39 or not sees(q.at, line):
		_drop(q)
		return
	if _carry(q, line) and along >= float(q.far):
		_wait(q)


func _sweep(q: Dictionary, dt: float, back: bool) -> void:
	var a: Vector3 = q.at
	var b: Vector3 = q.origin if back else q.origin + q.dir * q.far
	var to := a.move_toward(b, float(cfg.flight_mps) * dt)
	if not sees(a, to):
		_drop(q)
		return
	for hit: Dictionary in Cargo.crossed(self, a, to, float(cfg.sweep_m)):
		if _impact(q, hit.fighter, hit.part, hit.at, back):
			if q.stage == "spent":
				return
			if not back:
				if _carry(q, to):
					_wait(q)
				return
	if not _carry(q, to) or to.distance_squared_to(b) > 0.00001:
		return
	if not back:
		_wait(q)
		return
	if spec.form in ["beam", "bolt", "burst", "nova", "imbue"]:
		_keep(q.item)
		q.item = {}
	note("rewound", q.id)
	cue("hand_open", b)
	_drop(q)


func _tick(q: Dictionary, dt: float) -> void:
	match q.stage:
		"out":
			_outbound(q, dt)
		"wait":
			if age < float(q.open):
				return
			if spec.form == "nova" and flights.any(func(e): return e.stage == "out" or (e.stage == "wait" and age < float(e.open))):
				return
			q.stage = "back"
			cue("hand_open", q.at)
			note("reversing", q.id)
		"back":
			_sweep(q, dt, true)


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
		reply = coat_grab(source.grabbed_by, source.torso.global_position)
		coat = 0.0
		note("shed")
	if not reply.is_empty():
		_counter()
	if not trap.is_empty():
		_spring()
	if not slots.is_empty() or post_at.is_finite():
		_station()
	if spec.form == "beam":
		beam_path = stream(dt)
		if not beam_path.is_empty() and _replay and flights.is_empty() and _rounds < 3 and age >= _next_launch:
			_throw(beam_path.from, beam_path.dir, float(cfg.beam_m), 0.55)
			_rounds += 1
			_next_launch = age + float(cfg.lap_s)
	for q: Dictionary in flights.duplicate():
		_tick(q, dt)
	echo_hits = echo_hits.filter(func(x): return age - float(x.t) < float(cfg.bang_s))
	if not loaded_item.is_empty():
		var arm := casting_arm()
		if age >= _expiry or arm == null or not Cargo.move(self, loaded_item, arm.global_position + UP * 0.18):
			_drop_ready()


func busy() -> bool:
	return not flights.is_empty() or not slots.is_empty() or post_at.is_finite() or not loaded_item.is_empty() or not reply.is_empty() or not echo_hits.is_empty()


func hazard(at: Vector3) -> Vector3:
	for q: Dictionary in flights:
		if q.at != q.origin:
			var point := Geometry3D.get_closest_point_to_segment(at + UP, q.at, q.origin)
			if point.distance_to(at + UP) < 0.67:
				return point
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for a: Vector3 in slots:
		if near_flat(at, a, 0.74):
			return a
	return post_at if post_at.is_finite() and near_flat(at, post_at, float(cfg.rise_m)) else Vector3.INF


func _deflect(at: Vector3, r: float, chaos: bool) -> void:
	if retired:
		return
	var area := r + float(cfg.hand_m)
	var hit := false
	for q: Dictionary in flights.duplicate():
		if at.distance_to(q.at) > area or not sees(at, q.at):
			continue
		hit = true
		if not chaos or q.stage != "out":
			_drop(q)
	if not loaded_item.is_empty() and at.distance_to(loaded_item.where) <= area and not chaos:
		_drop_ready()
		hit = true
	if not trap.is_empty() and at.distance_to(trap.at) <= area:
		hit = true
		if not chaos:
			trap.clear()
	if post_at.is_finite() and at.distance_to(post_at) <= area:
		hit = true
		if not chaos:
			post_at = Vector3.INF
	for a: Vector3 in slots.duplicate():
		if at.distance_to(a) <= area:
			hit = true
			if not chaos:
				slots.erase(a)
	if coat > 0.0 and source.torso.global_position.distance_to(at) <= area:
		hit = true
		if not chaos:
			coat = 0.0
	if hit:
		_replay = _replay and not chaos
		if not chaos and spec.form == "beam":
			held = -1.0
			beam_path.clear()
		note("unwound" if chaos else "dropped", at)


func arcane(at: Vector3, r: float) -> void:
	_deflect(at, r, false)


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if school == "chaos":
		_deflect(at, r, true)
	elif school in ["earth", "metal", "blades", "telekinesis"]:
		for q: Dictionary in flights.duplicate():
			if q.stage == "back" and at.distance_to(q.at) < r + 0.16 and sees(at, q.at):
				_drop(q)
				note("batted", at)


func blade(a: Vector3, b: Vector3, r: float) -> void:
	for q: Dictionary in flights.duplicate():
		if q.stage == "back" and Geometry3D.get_closest_point_to_segment(q.at, a, b).distance_to(q.at) < r + 0.14:
			note("batted", q.at)
			_drop(q)


func _clear() -> void:
	for q: Dictionary in flights.duplicate():
		_drop(q)
	_drop_ready()
	slots.clear()
	beam_path.clear()
	post_at = Vector3.INF
	coat = 0.0
	held = -1.0
	trap.clear()
	reply.clear()
	echo_hits.clear()


func retire() -> void:
	super()
	_clear()


func _exit_tree() -> void:
	_clear()
	super()


func paint(out: Array) -> void:
	Echo.paint(self, out)


func glows() -> Array:
	if flights.is_empty():
		return []
	return [{"at": flights[0].at, "c": Echo.GOLD[1] if flights[0].stage == "back" else Echo.DARK[1], "r": 2.3, "e": 0.81}]
