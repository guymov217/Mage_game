extends "res://scripts/duel/pairs/pair_forms.gd"
## A violet hand makes an object or opens around one. The object that
## contacts the body is pure force, so a hit never adds a second TK grip.
const Art := preload("res://scripts/duel/pairs/force_order_art.gd")
const Palm := preload("res://scripts/duel/pairs/searing_lips.gd")
var cubes := false
var ray := {}
var sites := []
var prints := []
var _scan_at := 0.0
var _queued_until := 0.0
var _touched := {}


func start() -> void:
	cubes = spec.subject == "telekinesis"
	lasting = true
	court.hits.landed.connect(_landed)
	super()


func release_look() -> Dictionary:
	return {"chunks": [Art.VIOLET, Art.INK] if spec.subject == "telekinesis" else [Art.WHITE, Art.LILAC],
		"light": Art.LILAC, "sparks": [Art.WHITE, Art.VIOLET], "shape": "block", "n": 13}


func bolt() -> void:
	_send(ev.aim_dir, 1.0)
	cue("hand_close" if cubes else "hand_open", ev.tip)


func burst() -> void:
	for i in range(-1, 2):
		_send(ev.aim_dir.rotated(UP, float(i) * deg_to_rad(float(cfg.burst_deg))), 1.0 / 3.0)
	cue("hand_close" if cubes else "hand_open", ev.tip)


func _send(d: Vector3, k: float) -> void:
	var calm := is_instance_valid(court.hud) and bool(court.hud.reduce_motion)
	var p := throw_body(spec.subject, budget * k, _contact.bind(k), Art.flight.bind(cubes, calm), ev.tip, d, float(cfg.bolt_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.mass_kg = k * (Tuning.f("combo.tk_arcane.cube_mass") if cubes else 0.3)
		p.g = 0.0
		p.can_sever = false
		p.kind = "blunt"
		p.set_meta(&"violet_share", k)


func _contact(p: SolidPieces.Piece, hit: Dictionary, k: float) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
		return
	if is_instance_valid(hit.get("fighter")):
		if not _touch(hit.fighter, hit.part, hit.at, hit.dir, k):
			return
	else:
		note("cover", hit.at)
		cue("impact_stone", hit.at)
	stopped(hit)


func beam() -> void:
	super()
	_channel(0.0)
	cue("hand_close" if cubes else "hand_open", ev.tip)


func _channel(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty():
		return
	var f: Fighter = ray.hit.get("fighter")
	if _allowed(f):
		if not _touched.has(f.get_instance_id()):
			_touch(f, ray.hit.part, ray.hit.at, ray.dir, 1.0)
		elif not cubes and not friend(f) and not warded(f, ray.dir, ray.hit.at, spec.subject):
			sustain(f, dt)
	line(dt)


func wall() -> void:
	for at: Vector3 in row(int(cfg.post_n), float(cfg.half_m)):
		_warn(at, float(cfg.arm_s))
	if not sites.is_empty():
		cue("hand_close" if cubes else "hand_open", sites[sites.size() >> 1].at)


func raise() -> void:
	var at := spot_ahead()
	if at.is_finite():
		_warn(at, float(cfg.rise_s))
		cue("orb_seat", at)


func _warn(at: Vector3, delay: float) -> void:
	if sees(ev.tip, at + UP * 0.81):
		sites.append({"at": at, "ready": age + delay})


func _watch() -> void:
	var reach := float(cfg.rise_m) if spec.form == "raise" else 0.87
	for site: Dictionary in sites.duplicate():
		if age >= spec.duration_s:
			sites.erase(site)
			continue
		if age < float(site.ready):
			continue
		var mid: Vector3 = site.at + UP * 0.97
		for f: Fighter in others():
			if not _allowed(f) or _touched.has(f.get_instance_id()) or flat_gap(f, site.at) > reach:
				continue
			var p := brushes(f, mid, reach + 0.43) if f is Creature else f.torso
			if not cubes and not f is Creature:
				var fore := Palm.hand(f, mid)
				if _live(fore) and mid.distance_to(fore.global_position) <= 0.89:
					p = fore
			if not _live(p):
				continue
			var point := skin_at(f, mid) if f is Creature else p.global_position
			if absf(point.y - mid.y) < 1.17 and sees(mid, point):
				_touch(f, p, point, point - mid, 1.0)
		if cubes and age >= float(site.ready) + 0.12:
			solidify(site)
			sites.erase(site)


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
		if _touch(f, p, p.global_position, p.global_position - at, 1.0):
			under(f, at)
		return
	trap.erase("stepper")


func nova() -> void:
	var at := source.torso.global_position
	for q: Array in near(at, float(cfg.nova_m)):
		var point := skin_at(q[0], at)
		_touch(q[0], q[2], point, point - at, 1.0)
	cue("hand_close" if cubes else "hand_open", at)
	stations(at)


func imbue() -> void:
	set_coat(_shed)
	clothe()
	cue("orb_seat", source.torso.global_position)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if retired or not _live(p):
		return
	if not told.has("shed"):
		splash(p.global_position, UP, 7, 1.63, 0.046, Art.BLUE, 0.63)
		note("shed", p)
	if h.school == "space" or (cubes and h.school == "arcane"):
		cancel_at(p.global_position, 0.46, h.school)
	else:
		answer(h, p)


func _allowed(f: Fighter) -> bool:
	return not retired and home.can_hit(f) and f != source and not DuelDodge.passing(f) and not blocked.has(f.get_instance_id()) \
		and (f is Creature or not cubes or not friend(f))


static func _live(p: VoxelPart) -> bool:
	return is_instance_valid(p) and not p.missing and not p.severed


func _touch(f: Fighter, p: VoxelPart, at: Vector3, d: Vector3, k: float) -> bool:
	if not _allowed(f) or not _live(p) or p.fighter != f or _touched.has(f.get_instance_id()):
		return false
	var way := d.normalized() if not d.is_zero_approx() else flat_aim()
	if not f is Creature and friend(f):
		if help(f):
			_touched[f.get_instance_id()] = true
			_open(at, way)
			return true
		return false
	if warded(f, way, at, spec.subject):
		return false
	_touched[f.get_instance_id()] = true
	var j := maxf(Tuning.f("combo.min_body_impact"), budget * k * float(cfg.hit_k))
	if cubes:
		j = minf(j, Tuning.f("combo.tk_arcane.cube_mass") * float(cfg.bolt_mps) * k)
	var h := blow(f, p, at, way, j, "arcane", "blunt")
	if h == null:
		return false
	h.set_meta(&"school_trial", true)
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"force_order", get_instance_id())
	eats(h, float(cfg.gouge_m) * clampf(sqrt(spec.power * k), 0.61, 1.0))
	_queued_until = age + 0.18
	var axis := way.slide(UP).normalized()
	var speed := float(cfg.push_mps) * clampf(sqrt(spec.power * k), 0.68, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	# The moving Rune top supplies the lift. A second, sideways impulse
	# here used to throw the rider outside the footprint before it rose.
	if cubes and spec.form == "rune":
		speed = 0.0
	pay_off(f, flat_aim() if axis.is_zero_approx() else axis, speed, Art.pay(cubes), "arcane")
	_open(h.point, way)
	if f is Creature:
		deliver(f, p)
	note("hit", p)
	return true


func _open(at: Vector3, way: Vector3) -> void:
	prints.append({"at": at, "dir": way, "t": age})
	cue("impact_stone" if cubes else "hand_open", at)


func _landed(h: HitEvent, f: Fighter, p: VoxelPart, res: Dictionary) -> void:
	if h.get_meta(&"force_order", 0) != get_instance_id() or not _allowed(f) or not _live(p) or f is Creature:
		return
	if not res.is_empty() and not res.get("blocked", false) and not res.get("clot", false) and not res.get("cocoon", false):
		deliver(f, p)


func stopped(_hit: Dictionary) -> void: pass
func sustain(_f: Fighter, _dt: float) -> void: pass
func line(_dt: float) -> void: pass
func stations(_at: Vector3) -> void: pass
func clothe() -> void: pass
func answer(_h: HitEvent, _p: VoxelPart) -> void: pass
func help(_f: Fighter) -> bool: return false
func under(_f: Fighter, _at: Vector3) -> void: pass
func solidify(_site: Dictionary) -> void: pass
func deliver(_f: Fighter, _p: VoxelPart) -> void: pass
func cancel_at(_at: Vector3, _r: float, _school: String) -> void: pass
func advance(_dt: float) -> void: pass
func picture(_out: Array, _t: float) -> void: pass
func clear_objects() -> void: pass
func active() -> bool: return false


func work(dt: float) -> void:
	if retired:
		return
	if not is_instance_valid(source) or not source.alive:
		retire()
		return
	if not cubes:
		for p: SolidPieces.Piece in thrown:
			if not p.in_flight() or p.ward_hit:
				continue
			var hit := meet_friend(p)
			if not hit.is_empty() and sees(p.pos, hit.at):
				_contact(p, hit, float(p.get_meta(&"violet_share")))
	if held >= 0.0:
		_channel(dt)
	else:
		ray.clear()
	_trigger()
	if age >= _scan_at and not sites.is_empty():
		_scan_at = age + float(cfg.scan_s)
		_watch()
	prints = prints.filter(func(q): return age - float(q.t) < 0.36)
	advance(dt)


func busy() -> bool:
	return not sites.is_empty() or age < _queued_until or not prints.is_empty() or active()


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	for site: Dictionary in sites:
		if near_flat(site.at, at, float(cfg.rise_m) if spec.form == "raise" else 0.87):
			return site.at
	return Vector3.INF


func felt(school: String, at: Vector3, r: float, _energy: float, _from: Vector3) -> void:
	if retired or (school != "space" and (not cubes or school != "arcane")):
		return
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r + p.radius:
			p.state = SolidPieces.GONE
			note("swallowed" if school == "space" else "opened", p.pos)
	if not trap.is_empty() and trap.at.distance_to(at) <= r + 0.24:
		trap.clear()
	if not ray.is_empty() and Geometry3D.get_closest_point_to_segment(at, ray.from, ray.to).distance_to(at) <= r:
		held = -1.0
		ray.clear()
	for site: Dictionary in sites.duplicate():
		if (site.at + UP * 0.94).distance_to(at) <= r + 0.58:
			sites.erase(site)
	cancel_at(at, r, school)


func retire() -> void:
	super()
	clear_objects()
	held = -1.0
	ray.clear()
	sites.clear()
	trap.clear()
	prints.clear()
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
	if not sites.is_empty():
		return [{"at": sites[sites.size() >> 1].at + UP, "c": Art.LILAC, "e": 1.97, "r": 3.04}]
	if not prints.is_empty():
		return [{"at": prints.back().at, "c": Art.WHITE, "e": 1.42, "r": 2.53}]
	return []
