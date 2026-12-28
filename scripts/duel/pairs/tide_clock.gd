extends "res://scripts/duel/pairs/pair_forms.gd"
## The same two glyphs in reverse. Water holds a snapshot of the splash.
## Time ages the splash while the enclosing bubble is still young.
const Art := preload("res://scripts/duel/pairs/tide_clock_art.gd")
const Hour := preload("res://scripts/duel/pairs/hour_field.gd")
var clockwork := Hour.new()
var crown := false
var ray := {}
var sites := []
var pockets := []
var prints := []
var _scan_at := 0.0
var _beam_cast := false
var _touched := {}
var _serial := 0


func start() -> void:
	crown = spec.subject == "water"
	lasting = true
	clockwork.bind(self)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.SEA, Art.BLUE] if spec.subject == "water" else [Art.HONEY, Art.PEARL],
		"light": Art.FOAM if spec.subject == "water" else Art.HONEY, "sparks": [Art.WHITE, Art.HONEY], "shape": "block", "n": 14}


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("bubble_in", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, float(i) * deg_to_rad(float(cfg.burst_deg))), 1.0 / 3.0)
	cue("rain_blown", ev.tip)


func _send(d: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body(spec.subject, budget * k, _contact.bind(k), Art.flight.bind(crown, calm), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.g = 0.0
		p.can_sever = false
		p.kind = "blunt"


func _contact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		_touch(hit.fighter, hit.part, hit.at, hit.dir, k)
		return
	var at: Vector3 = hit.at - hit.dir * 0.11
	if hit.get("floor", false):
		at += UP * 0.76
	_pocket(at, at)
	note("cover", hit.at)


func beam() -> void:
	super()
	_channel(0.0)
	cue("rain_blown", ev.tip)


func _channel(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty():
		return
	var f: Fighter = ray.hit.get("fighter")
	if _allowed(f):
		_touch(f, ray.hit.part, ray.hit.at, ray.dir, 1.0)
	# The first frozen jet stays in the world. Swinging the wand cannot
	# draw another whole field every frame or follow a running target.
	if not _beam_cast and not retired and (not is_instance_valid(f) or not blocked.has(f.get_instance_id())):
		_beam_cast = true
		var a: Vector3 = ray.from
		var b: Vector3 = ray.to
		var gap := a.distance_to(b)
		if gap > 0.4:
			_pocket(a.lerp(b, minf(0.78, 1.38 / gap)), b - ray.dir * 0.08)


func wall() -> void:
	for at: Vector3 in row(int(cfg.post_n), float(cfg.half_m)):
		_warn(at, float(cfg.arm_s))
	if not sites.is_empty():
		cue("rain_fall", sites[sites.size() >> 1].at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		_warn(at, float(cfg.rise_s))
		cue("orb_seat", at)


func _warn(at: Vector3, delay: float) -> void:
	if sees(ev.tip, at + UP * 0.81):
		sites.append({"at": at, "ready": age + delay, "open": false})


func _watch() -> void:
	var fountain := spec.form == "raise"
	var reach := float(cfg.rise_m) if fountain else 0.97
	for site: Dictionary in sites.duplicate():
		if age > float(site.ready) + float(cfg.window_s) * 0.76:
			sites.erase(site)
			continue
		if age < float(site.ready):
			continue
		var mid: Vector3 = site.at + UP * 0.97
		for f: Fighter in others():
			if not _allowed(f) or _touched.has(f.get_instance_id()) or flat_gap(f, site.at) > reach:
				continue
			var p := brushes(f, mid, reach + 0.46) if f is Creature else f.torso
			if not _live(p):
				continue
			var point := skin_at(f, mid) if f is Creature else p.global_position
			if absf(point.y - mid.y) < (2.35 if fountain else 1.21) and sees(mid, point):
				_touch(f, p, point, point - mid if fountain else flat_aim(), 1.0)
		if not site.open:
			site.open = true
			_pocket(mid if not fountain else site.at + UP * 0.38, mid if not fountain else site.at + UP * 2.67)


func rune() -> void:
	var at := spot_ahead()
	if at.is_finite() and sees(ev.tip, at + UP * 0.21):
		set_trap(at, spec.radius_m)
		cue("rune_carve", at)


func _trigger() -> void:
	if trap.is_empty() or age < float(trap.arm):
		return
	for f: Fighter in others():
		if not _allowed(f) or f.in_air() or flat_gap(f, trap.at) > float(trap.r):
			continue
		if trap.get("stepper", 0) != f.get_instance_id():
			trap["stepper"] = f.get_instance_id()
			return
		var at: Vector3 = trap.at
		var p := brushes(f, at + UP * 0.41, float(trap.r) + 0.35) if f is Creature else leg(f)
		if not _live(p) or not sees(at + UP * 0.16, p.global_position):
			continue
		trap.clear()
		note("sprung", f)
		_touch(f, p, p.global_position, p.global_position - at, 1.0)
		return
	trap.erase("stepper")


func nova() -> void:
	var at := source.torso.global_position
	for q: Array in near(at, float(cfg.nova_m)):
		var point := skin_at(q[0], at)
		_touch(q[0], q[2], point, point - at, 1.0)
	cue("bubble_in", at)
	stations(at)


func imbue() -> void:
	set_coat(_shed)
	clothe()
	cue("orb_seat", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not _live(p) or h.kind == "burn" or h.momentum() <= 0.0:
		return
	note("shed", p)
	if h.school == "chaos" or (crown and h.school == "ice"):
		cancel(p.global_position, 0.88, h.school)
		return
	splash(p.global_position, UP, 7, 1.63, 0.046, Art.SPRAY, 0.63)
	answer()


func _allowed(f: Fighter) -> bool:
	if retired or not home.can_hit(f) or f == source or DuelDodge.passing(f) or blocked.has(f.get_instance_id()):
		return false
	if f is Creature:
		return int((f as Creature).memory.get("summoner", -1)) != source.slot
	return not friend(f)


static func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> void:
	if not _allowed(f) or not _live(p) or p.fighter != f or _touched.has(f.get_instance_id()):
		return
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if warded(f, way, at, spec.subject):
		return
	_touched[f.get_instance_id()] = true
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * k * float(cfg.hit_k))
	var h := blow(f, p, at, way, j, "water", "blunt")
	if h == null:
		return
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.61, 1.0))
	var centre := f.torso.global_position if not f is Creature else at
	var pocket := _pocket(centre, centre)
	var axis := way.slide(UP).normalized()
	if axis.is_zero_approx():
		axis = flat_aim()
	prepare(f, p, h, axis, k, pocket)
	if not crown:
		# The first shove belongs to the bubble as well.
		_sync(0.0)
	var speed := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, axis, speed, Art.pay(crown), "water")
	prints.append({"at": h.point, "dir": way, "t": age})
	cue("bubble_pop", h.point)
	note("hit", p)


func _pocket(a: Vector3, b: Vector3) -> Dictionary:
	if not a.is_finite() or not b.is_finite() or pockets.size() >= int(cfg.zone_n):
		return {}
	_serial += 1
	var q := {"id": _serial, "a": a, "b": b, "born": age, "end": age + float(cfg.window_s), "r": radius()}
	pockets.append(q)
	note("crown" if crown else "bubble", a)
	return q


static func closest(q: Dictionary, at: Vector3) -> Vector3:
	return q.a if q.a == q.b else Geometry3D.get_closest_point_to_segment(at, q.a, q.b)


func _sync(dt: float) -> void:
	clockwork.clear()
	for q: Dictionary in pockets:
		clockwork.add(q.a, q.b, float(q.r), factor(), float(q.end) - age, crown)
	clockwork.step(dt)


func factor() -> float: return 1.0
func radius() -> float: return 1.0
func stations(_at: Vector3) -> void: pass
func clothe() -> void: pass
func answer() -> void: pass
func prepare(_f: Fighter, _p: VoxelPart, _h: HitEvent, _axis: Vector3, _k: float, _q: Dictionary) -> void: pass
func advance(_dt: float) -> void: pass
func finish(_q: Dictionary) -> void: pass
func picture(_out: Array, _t: float) -> void: pass
func clear_objects() -> void: pass
func active() -> bool: return false


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if held >= 0.0:
		_channel(dt)
	else:
		ray.clear()
	_trigger()
	if age >= _scan_at and not sites.is_empty():
		_scan_at = age + float(cfg.scan_s)
		_watch()
	prints = prints.filter(func(q): return age - float(q.t) < 0.31)
	for q: Dictionary in pockets.duplicate():
		if age >= float(q.end):
			pockets.erase(q)
			finish(q)
	_sync(dt)
	advance(dt)


func busy() -> bool:
	return not sites.is_empty() or not pockets.is_empty() or not prints.is_empty() or active()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for site: Dictionary in sites:
		if near_flat(site.at, at, float(cfg.rise_m) if spec.form == "raise" else 0.97):
			return site.at
	for q: Dictionary in pockets:
		var foot := closest(q, at + UP * 0.84)
		if near_flat(foot, at, float(q.r)):
			return foot
	return Vector3.INF


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or (school != "chaos" and (not crown or school != "ice")):
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			if school == "ice":
				var side := p.vel.cross(UP).normalized()
				splash(p.pos, side, 11, 3.21, 0.063, Art.SPRAY, 0.58)
			note("deflected" if school == "ice" else "popped", p.pos)
	if not trap.is_empty() and trap.at.distance_to(at) <= r + 0.24:
		trap.clear()
	if not ray.is_empty() and Geometry3D.get_closest_point_to_segment(at, ray.from, ray.to).distance_to(at) <= r:
		held = -1.0
		ray.clear()
	for site: Dictionary in sites.duplicate():
		if (site.at + UP * 0.94).distance_to(at) <= r + radius():
			sites.erase(site)
	cancel(at, r, school)


func cancel(at: Vector3, r: float, school: String) -> void:
	var count := 0
	for q: Dictionary in pockets.duplicate():
		var mid := closest(q, at)
		if mid.distance_to(at) <= r + float(q.r) and sees(mid, at):
			pockets.erase(q)
			count += 1
	if count > 0:
		note("shattered" if school == "ice" else "popped", at)
		cue("ice_crack" if school == "ice" else "bubble_pop", at)
		splash(at, UP, 11, 2.4, 0.042, Art.SPRAY, 0.82)
		_sync(0.0)


func retire() -> void:
	super()
	clear_objects()
	held = -1.0
	ray.clear()
	sites.clear()
	trap.clear()
	prints.clear()
	pockets.clear()
	clockwork.clear()
	coat = 0.0
	for p: SolidPieces.Piece in thrown:
		if p.in_flight():
			p.state = SolidPieces.GONE


func _exit_tree() -> void:
	clear_objects()
	super()


func paint(out: Array) -> void:
	var t := 0.0 if is_instance_valid(court.hud) and bool(court.hud.reduce_motion) else age
	Art.paint(self, out, t)
	picture(out, t)


func glows() -> Array:
	if not pockets.is_empty():
		return [{"at": pockets[0].a, "c": Art.HONEY, "e": 1.42, "r": 2.28}]
	if not sites.is_empty():
		return [{"at": sites[sites.size() >> 1].at + UP, "c": Art.FOAM if crown else Art.HONEY, "e": 1.83, "r": 2.88}]
	if not prints.is_empty():
		return [{"at": prints.back().at, "c": Art.WHITE, "e": 1.32, "r": 2.42}]
	return []
