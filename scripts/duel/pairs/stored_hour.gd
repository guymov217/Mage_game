extends "res://scripts/duel/pairs/tide_clock.gd"
## The Time body. No global clock changes. The bubble resolves both the
## landing and its own field entries through the same paid cast ledger.
const Cargo := preload("res://scripts/duel/pairs/hour_cargo.gd")
const Amber := preload("res://scripts/duel/pairs/stored_hour_art.gd")
var parcels := []
var supplies := []
var burst_at := []
var sender := {}
var turned := {}
var caught := {}
var _stock_count := 0
var _next_grab := 0.0
var _void := false


func radius() -> float: return float(cfg.bubble_m)
func factor() -> float: return float(cfg.factor)
func is_hand() -> bool: return spec.payload == "telekinesis"
func release_look() -> Dictionary:
	return {"chunks": Amber.SUN, "sparks": Amber.PALM if is_hand() else Amber.AIR, "n": 12, "light": Amber.SUN[2]}


func _send(d: Vector3, k: float) -> void:
	var p := throw_body("time", budget * k, _contact.bind(k), Amber.flight.bind(is_hand()), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.can_sever = false
		p.kind = "blunt"


func _allowed(f: Fighter) -> bool:
	return is_instance_valid(f) and f.alive and is_instance_valid(f.torso) and super(f)


func _pocket(a: Vector3, b: Vector3) -> Dictionary:
	var q := super(a, b)
	if not q.is_empty():
		q.dir = flat_aim()
		q.users = {}
		q.stock = []
		q.haze = []
		q.wind = 0.0
		q.fired = false
		q.single = 0
	return q


func inside(q: Dictionary, at: Vector3, pad := 0.0, skip: Node = null) -> bool:
	var near := closest(q, at)
	if near.distance_to(at) > float(q.r) + pad or not Cargo.clear(self, near, at, skip):
		return false
	if q.has("cone"):
		var v: Vector3 = at - q.a
		var fwd: Vector3 = q.dir
		var depth := fwd.dot(v)
		if depth < 0.0 or depth > float(q.cone) or v.slide(fwd).length() > 0.29 + depth * tan(deg_to_rad(float(cfg.burst_deg))) + pad:
			return false
	return true


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if not _allowed(f) or not _live(p) or p.fighter != f or _touched.has(f.get_instance_id()):
		return
	var axis := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, axis, at, "time"):
		return
	var id := f.get_instance_id()
	var q := {}
	for existing: Dictionary in pockets:
		if inside(existing, at) or inside(existing, f.torso.global_position):
			q = existing
			break
	if q.is_empty():
		var point := at if f is Creature else f.torso.global_position
		q = _pocket(point, point)
	if q.is_empty():
		return
	var h := blow(f, p, at, axis, budget * k * float(cfg.hit_k), "time")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.61, 1.0))
	_touched[id] = true
	q.users[id] = f
	if spec.form == "imbue":
		q.single = id
		q.dir = axis.slide(UP).normalized()
		if q.dir.is_zero_approx():
			q.dir = flat_aim()
	elif spec.form == "rune":
		q.dir = flat_aim().cross(UP)
	elif spec.form == "raise":
		q.dir = UP
	_sync(0.0)
	var push := axis.slide(UP).normalized()
	var power := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, push if not push.is_zero_approx() else flat_aim(), power, Amber.stain(is_hand()), "time")
	cue("bubble_pop", h.point)
	note("pressure", id)


func _sync(dt: float) -> void:
	clockwork.clear()
	for q: Dictionary in pockets:
		var left := float(q.end) - age
		if q.has("cone"):
			for j in 5:
				var centre: Vector3 = q.a.lerp(q.b, (j + 0.5) / 5.0)
				var r := minf(float(q.r), 0.32 + float(q.cone) * (j + 0.5) / 5.0 * tan(deg_to_rad(float(cfg.burst_deg))))
				clockwork.add(centre, centre, r, factor(), left)
		else:
			clockwork.add(q.a, q.b, float(q.r), factor(), left)
	clockwork.step(dt)


func _channel(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty():
		return
	var f: Fighter = ray.hit.get("fighter")
	if not _beam_cast:
		_beam_cast = true
		var a: Vector3 = ray.from
		var b: Vector3 = ray.to
		if a.distance_to(b) > 0.41:
			var q := _pocket(a.lerp(b, minf(0.79, 1.24 / a.distance_to(b))), b - ray.dir * 0.07)
			if not q.is_empty():
				q.r = float(cfg.ray_m)
	if _allowed(f) and not pockets.is_empty() and inside(pockets[0], ray.hit.at, 0.18):
		_touch(f, ray.hit.part, ray.hit.at, ray.dir, 1.0)


func burst() -> void:
	var a := ev.tip
	var q := _pocket(a, a + ev.aim_dir * float(cfg.fan_m))
	if q.is_empty():
		return
	q.dir = ev.aim_dir
	q.cone = float(cfg.fan_m)
	q.r = float(cfg.fan_m) * tan(deg_to_rad(float(cfg.burst_deg))) + 0.29
	cue("bubble_in", a)
	_entries(q)


func nova() -> void:
	var a := source.torso.global_position
	var q := _pocket(a, a)
	if not q.is_empty():
		q.r = float(cfg.nova_m)
		_entries(q)
		cue("bubble_in", a)


func _watch() -> void:
	if sites.is_empty() or age < float(sites[0].ready):
		return
	var a: Vector3 = sites[0].at
	var b: Vector3 = sites.back().at
	sites.clear()
	var q: Dictionary
	if spec.form == "raise":
		var aim := a
		var best := float(cfg.rise_m)
		for f: Fighter in others():
			if not _allowed(f):
				continue
			var foot := ground(f.torso.global_position)
			if foot.is_finite() and foot.distance_to(a) < best and sees(a + UP * 0.18, foot + UP * 0.18):
				aim = foot
				best = a.distance_to(foot)
		q = _pocket(aim + UP * 0.27, aim + UP * float(cfg.rise_m))
		if not q.is_empty():
			q.dir = UP
	else:
		q = _pocket(a + UP * 0.94, b + UP * 0.94)
		if not q.is_empty():
			q.r = 0.91
	if not q.is_empty():
		_entries(q)


func _entries(q: Dictionary) -> void:
	if spec.form == "imbue":
		return
	for f: Fighter in others():
		if not _allowed(f) or _touched.has(f.get_instance_id()):
			continue
		var mid := closest(q, f.torso.global_position)
		var at := skin_at(f, mid)
		if not inside(q, at) and not inside(q, f.torso.global_position):
			continue
		var p := brushes(f, at, 1.13) if f is Creature else f.torso
		if not is_instance_valid(p):
			continue
		var d: Vector3 = q.dir
		if spec.form in ["nova", "burst"]:
			d = at - (q.a as Vector3)
		_touch(f, p, at, d, 1.0)


func _shed(h: HitEvent, sleeve: VoxelPart) -> void:
	if retired or coat <= 0.0 or not _live(sleeve):
		return
	coat = 0.0
	note("shed")
	if h.school != "chaos":
		sender = coat_hit(h, sleeve.global_position)


func payload_hit(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, mass: float) -> bool:
	if retired or not _allowed(f) or not _live(p) or p.fighter != f or warded(f, d, at, "time"):
		return false
	var first := not struck.has(f.get_instance_id())
	var j := budget * Tuning.f("combo.payload_share") * clampf(mass, 0.21, 1.0)
	var h := blow(f, p, at, d, j, "time")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * 0.67)
	if first:
		pay_off(f, d, float(cfg.push_mps) * 0.58, Amber.stain(is_hand()), "time")
	else:
		Knockback.push_only(f, minf(j, Knockback.body_mass(f) * 0.79), d, at, "time")
	note("payload_contact", f.get_instance_id())
	return true


func return_hit(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("return_ward")
	elif is_instance_valid(hit.get("fighter")):
		payload_hit(hit.fighter, hit.part, hit.at, hit.dir, p.mass_kg)


func _answer() -> void:
	var reply := sender
	sender = {}
	var a: Vector3 = reply.at
	for f: Fighter in others():
		if not _allowed(f) or not coat_from(f, reply):
			continue
		var p := brushes(f, a, float(cfg.reach_m)) if f is Creature else f.torso
		if is_instance_valid(p):
			var at := p.to_global(p.to_local(a).clamp(-p.half_ext, p.half_ext))
			if a.distance_to(at) <= float(cfg.reach_m) and sees(a, at):
				_touch(f, p, at, at - a, 1.0)
				if _touched.has(f.get_instance_id()):
					note("returned", f.get_instance_id())
		break


func work(dt: float) -> void:
	if not retired and is_instance_valid(source) and source.alive:
		if coat > 0.0 and is_instance_valid(source.grabbed_by) and source.grabbed_by is Fighter:
			coat = 0.0
			sender = coat_grab(source.grabbed_by, source.torso.global_position)
			note("shed")
		if not sender.is_empty():
			_answer()
	super(dt)


func handle_load(_q: Dictionary, _dt: float) -> void: pass
func travel(_dt: float) -> void: pass
func discharge(_q: Dictionary, _k: float) -> void: pass
func reset_payload() -> void: pass


func advance(dt: float) -> void:
	burst_at = burst_at.filter(func(q): return age - float(q.born) < float(cfg.breathe_s))
	var scan := age >= _next_grab
	if scan:
		_next_grab = age + float(cfg.scan_s)
	for q: Dictionary in pockets:
		if scan:
			_entries(q)
			if not _void:
				Cargo.collect(self, q)
		if not _void:
			handle_load(q, dt)
	travel(dt)


func finish(q: Dictionary) -> void:
	if not q.fired:
		discharge(q, 1.0)
		q.fired = true
	Cargo.free_all(self, q)


func cancel(at: Vector3, r: float, _school: String) -> void:
	if coat > 0.0 and at.distance_to(source.torso.global_position) < r:
		coat = 0.0
		note("popped", at)
	for q: Dictionary in pockets.duplicate():
		var mid := closest(q, at)
		if mid.distance_to(at) > float(q.r) + r or not sees(mid, at):
			continue
		pockets.erase(q)
		if not q.fired:
			discharge(q, 0.16 + 0.46 * clampf((age - float(q.born)) / float(cfg.window_s), 0.0, 1.0))
			q.fired = true
		Cargo.free_all(self, q)
		note("popped", mid)
		cue("bubble_pop", mid)
	_sync(0.0)


func active() -> bool:
	return not sender.is_empty() or not burst_at.is_empty() or not parcels.is_empty()


func clear_objects() -> void:
	for q: Dictionary in pockets:
		Cargo.free_all(self, q)
	sender.clear()
	reset_payload()
	parcels.clear()
	burst_at.clear()


func paint(out: Array) -> void:
	Amber.paint(out, self)


func glows() -> Array:
	if not pockets.is_empty():
		return [{"at": pockets[0].a, "c": Amber.SUN[2], "r": 2.87, "e": 0.81}]
	if not burst_at.is_empty():
		return [{"at": burst_at[0].at, "c": Amber.AIR[1], "r": 2.81, "e": 0.65}]
	return []
