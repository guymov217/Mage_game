extends "res://scripts/duel/pairs/pair_forms.gd"
## Metal + Ice. A magnet can steal the shot in flight. Once welded,
## the iron and frozen host move together until heat frees the collar.
const Iron := preload("res://scripts/duel/pairs/iron_sense.gd")
const Lock := preload("res://scripts/duel/pairs/shackle_lock.gd")
const Art := preload("res://scripts/duel/pairs/shackle_art.gd")
var lock: Lock
var rack: Array = []
var crab := {}
var tracks: Array = []
var broken: Array = []
var ray := {}
var _next := 0.0
var _reply := {}
var _shell := {"iced":true}
var _ring := {}


func start() -> void:
	lock = Lock.new(self)
	super()


func release_look() -> Dictionary:
	return {"chunks":Art.IRON, "sparks":[Art.BLUE,Art.GLINT], "light":Art.BLUE, "n":15}


func bolt() -> void:
	var p := throw_body("metal", budget * float(cfg.hit_k), _arrive, Art.flight.bind(_shell), ev.tip, ev.aim_dir, float(cfg.strike_mps))
	if p != null:
		p.hits = p.bounces + 1
		p.can_sever = false
		p.mass_kg = float(cfg.slug_kg)
		p.g = 0.0
		cue("brand_out", ev.tip)


func _arrive(p: SolidPieces.Piece, hit: Dictionary) -> void:
	if retired or not hit.get("first", false) or hit.get("curtain", false):
		return
	p.state = SolidPieces.GONE
	if p.ward_hit or hit.get("ward", false):
		note("ward")
	elif hit.get("fighter") != null:
		_clamp(hit.fighter, hit.part, hit.at, hit.dir, float(cfg.hit_k), _shell.iced)
	else:
		rattle(hit.at)
		note("cover", hit.at)


func caught_magnet(p: SolidPieces.Piece, at: Vector3) -> void:
	if not p.in_flight() or p not in thrown:
		return
	p.state = SolidPieces.GONE
	rattle(at)
	cue("brand_clang", at)
	note("intercept", at)


func _magnet(p: SolidPieces.Piece) -> bool:
	var lab: Node = home.lab()
	if not is_instance_valid(lab) or not is_instance_valid(lab.forces):
		return false
	for field: Dictionary in lab.forces.fields:
		if field.id != "metal" or field.owner == source or not is_instance_valid(field.target):
			continue
		var t := float(duel.clock) - float(field.begin)
		if t < 0.12 or t > 1.14 or field.props.size() + int(field.get("caught_iron", 0)) >= int(lab.cfg.max_props):
			continue
		var mid: Vector3 = field.target.torso.global_position if field.follow else field.at
		var r := float(lab.cfg.radius_m)
		if field.follow and (mid.distance_to(field.at) > r or not sees(mid, field.at)):
			continue
		if p.pos.distance_to(mid) < r and sees(mid, p.pos):
			field.caught_iron = int(field.get("caught_iron", 0)) + 1
			caught_magnet(p, mid)
			return true
	return false


func iron_sites(list: Array, _ignore: Fighter) -> void:
	# Only the loose weights are magnetic targets. Never expose a
	# frozen-on cuff to a tug that would pull the wearer along.
	for e: Dictionary in rack:
		list.append({"at": e.at})
	if not crab.is_empty():
		list.append({"at": crab.at + UP * 0.3})


func burst() -> void:
	var from := ev.tip
	var hits := 0
	for who: Array in near(from, float(cfg.burst_m)):
		var f: Fighter = who[0]
		var p: VoxelPart = who[2] if f is Creature else leg(f)
		if p == null:
			continue
		var way := from.direction_to(p.global_position)
		if flat_aim().angle_to(way.slide(UP)) > deg_to_rad(float(cfg.burst_deg)) or not sees(from, p.global_position):
			continue
		_run(from, p.global_position)
		if not f is Creature:
			for side: String in ["L","R"]:
				var fore: VoxelPart = f.arm[side].fore
				if is_instance_valid(fore) and not fore.severed and not fore.missing:
					_run(from, fore.global_position)
		_clamp(f, p, p.global_position, way, float(cfg.hit_k), true)
		hits += 1
	if hits == 0:
		for sign_: int in [-1,0,1]:
			_run(from, from + ev.aim_dir.rotated(UP, sign_ * 0.28) * float(cfg.burst_m))
	cue("brand_rack", from)


func _run(a: Vector3, b: Vector3) -> void:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,MASK))
	tracks.append({"a":a, "b":hit.get("position", b), "born":age})


func nova() -> void:
	_ring = {"base":feet_point() + UP * 0.23,"r":0.0}
	for point: Vector3 in ring(16, float(cfg.nova_m)):
		_run(_ring.base, point + UP * 0.25)
	cue("ice_crack", _ring.base)


func _spread(dt: float) -> void:
	var base: Vector3 = _ring.base
	var prev := float(_ring.r)
	_ring.r = minf(float(cfg.nova_m), prev + float(cfg.strike_mps) * dt)
	for f: Fighter in others():
		var d := flat_gap(f, base)
		if d < prev - 0.4 or d > float(_ring.r) + 0.28 or f.in_air():
			continue
		var p := leg(f)
		if p == null or not sees(base, p.global_position):
			continue
		_clamp(f, p, p.global_position, base.direction_to(p.global_position), float(cfg.hit_k), true)
	if float(_ring.r) >= float(cfg.nova_m):
		_ring.clear()


func beam() -> void:
	super()
	cue("charge_hum_rise", ev.tip)


func _stream(dt: float) -> void:
	ray = stream(dt)
	if ray.is_empty() or age < _next:
		return
	_next = age + float(cfg.beat_s)
	var h: Dictionary = ray.hit
	if h.get("fighter") != null:
		_clamp(h.fighter, h.part, ray.to, ray.dir, float(cfg.beam_k), true)


func wall() -> void:
	lasting = true
	for base: Vector3 in row(int(cfg.wall_n),float(cfg.wall_m)):
		if sees(base + UP * 0.085, base + UP * 1.88):
			var i := rack.size()
			rack.append({"base":base, "index":i, "at":base + UP * (0.36 if i % 2 else 1.02)})
	if not rack.is_empty():
		cue("brand_rack", rack[0].at)


func _close_rack() -> void:
	if age > float(cfg.wall_s):
		rack.clear()
		return
	if age < float(cfg.arm_s):
		return
	for e: Dictionary in rack.duplicate():
		for who: Array in near(e.at, float(cfg.catch_m)):
			var f: Fighter = who[0]
			if struck.has(f.get_instance_id()) or blocked.has(f.get_instance_id()):
				continue
			var p := brushes(f, e.at, float(cfg.catch_m))
			if p == null or not sees(e.at, p.global_position):
				continue
			var way := flat_aim() if (p.global_position - (e.at as Vector3)).dot(flat_aim()) >= 0.0 else -flat_aim()
			rack.erase(e)
			_run(e.at, p.global_position)
			_clamp(f, p, p.global_position, way, float(cfg.hit_k), true)
			note("sprang", e.at)
			break


func raise() -> void:
	var base := spot_ahead()
	if base.is_finite():
		lasting = true
		crab = {"at":base, "way":flat_aim(), "pace":0.0}
		cue("chunk_rise", base)
		home.scar.mark(base, 0.57, "frost")


## The crab scuttles along the actual floor. It cannot see through
## pillars, clear a gap or catch someone who jumps over its claws.
func _scuttle(dt: float) -> void:
	if age > float(cfg.crab_s):
		rattle(crab.at + UP * 0.25)
		crab.clear()
		return
	if age < float(cfg.arm_s) * 0.5:
		return
	var foot: Vector3 = crab.at
	var eye := foot + UP * 0.31
	var target: Fighter
	var part: VoxelPart
	var best := float(cfg.hunt_m)
	for f: Fighter in others():
		if f.in_air():
			continue
		var p := brushes(f, eye, best) if f is Creature else leg(f)
		if p == null or not sees(eye, p.global_position):
			continue
		var gap := eye.distance_to(p.global_position) - minf(0.72, p.half_ext.length())
		if gap < best:
			best = gap
			target = f
			part = p
	if part == null:
		return
	var d := eye.direction_to(part.global_position).slide(UP).normalized()
	if not d.is_zero_approx():
		crab.way = d
	if best <= float(cfg.claw_m):
		_run(eye, part.global_position)
		_clamp(target, part, part.global_position, crab.way, float(cfg.hit_k), true)
		rattle(eye)
		note("pinched", foot)
		crab.clear()
		return
	var step := d * dt * float(cfg.crab_mps)
	var next := ground(foot + step + UP * 0.18, 0.63)
	if next.is_finite() and absf(next.y - foot.y) < 0.23 and sees(eye, next + d * 0.34 + UP * 0.31):
		crab.at = next
		crab.pace += step.length()
		if not told.has("walked"):
			note("walked", foot)


func rune() -> void:
	var foot := spot_ahead()
	if foot.is_finite():
		set_trap(foot, float(cfg.rune_m))
		cue("rune_carve", foot)


func _ankle() -> void:
	var f := sprung(true)
	if f == null:
		return
	var from: Vector3 = trap.at + UP * 0.09
	var p := leg(f)
	if p != null and sees(from, p.global_position):
		_run(from, p.global_position)
		_clamp(f, p, p.global_position, (flat_aim() + UP * 0.43).normalized(), float(cfg.hit_k), true)
	trap.clear()


func imbue() -> void:
	set_coat(_shed)
	cue("brand_clang", ev.tip)


func _shed(h: HitEvent, p: VoxelPart) -> void:
	if coat <= 0.0 or not is_instance_valid(p):
		return
	coat = 0.0
	note("shed", p)
	if h.school != "fire":
		_reply = {"at":p.global_position, "id":h.caster_id}


func _fist() -> void:
	var from: Vector3 = _reply.at
	var arm := casting_arm()
	if arm != null:
		from = arm.global_position
	for who: Array in near(from, float(cfg.coat_m)):
		var f: Fighter = who[0]
		if not f is Creature and f.slot != int(_reply.id):
			continue
		var p := brushes(f, from, float(cfg.coat_m))
		if p != null and sees(from, p.global_position):
			_run(from, p.global_position)
			_clamp(f, p, p.global_position, from.direction_to(p.global_position), float(cfg.hit_k), true)
		break
	_reply.clear()


func _clamp(f: Fighter, p: VoxelPart, at: Vector3, dir: Vector3, k: float, iced: bool) -> void:
	if f == source or not home.can_hit(f) or not is_instance_valid(p) or p.missing or p.severed:
		return
	if DuelDodge.passing(f) and spec.form in ["bolt","beam","imbue"]:
		return
	var first := not struck.has(f.get_instance_id())
	var way := flat_aim() if dir.is_zero_approx() else dir.normalized()
	if (not first and spec.form != "beam") or warded(f, way, at, "metal"):
		return
	var h := blow(f, p, at, way, budget * k, "metal")
	if h == null:
		return
	h.set_meta(&"bone_safe", true)
	h.set_meta(&"school_trial", true)
	h.set_meta(&"shackle_hit", get_instance_id())
	eats(h, float(cfg.pit_m) * (1.0 if first else 0.51))
	if not first:
		lock.weight(f, p)
		return
	var push := way.slide(UP).normalized()
	var v := float(cfg.push_mps) * clampf(sqrt(spec.power), 0.81, 1.0) / maxf(0.1, Tuning.f("knockback.gain_hit"))
	pay_off(f, flat_aim() if push.is_zero_approx() else push, v, Art.dust(), "metal")
	if iced:
		lock.catch_at(f,p,h.point,-way)
	else:
		note("bare", p)
	cue("brand_clang", h.point)


func rattle(at: Vector3) -> void:
	splash(at, UP, 11, 2.1, 0.068, Art.IRON, 0.053, 0.872)
	broken.append({"at":at,"born":age})


func spark(at: Vector3, r: float) -> void:
	for p: SolidPieces.Piece in thrown:
		if not p.in_flight() or p.get_meta(&"lightning_bent", false) or p.pos.distance_to(at) > r or not sees(at, p.pos):
			continue
		p.vel = p.vel.rotated(UP, float(cfg.shock_rad) if p.vel.cross(at - p.pos).y >= 0.0 else -float(cfg.shock_rad))
		p.set_meta(&"lightning_bent", true)
		note("deflected", p.pos)
	for e: Dictionary in lock.active:
		if e.on.holds() and e.on.at().distance_to(at) <= r:
			splash(e.on.at(), UP, 5, 1.75, 0.045, [Art.GLINT], 1.43)
			note("insulated", e.p)


func flame(at: Vector3, r: float) -> void:
	lock.thaw(at, r)
	for p: SolidPieces.Piece in thrown:
		if p.in_flight() and p.pos.distance_to(at) <= r and sees(at, p.pos):
			_shell.iced = false
			note("stripped", p.pos)
	if not crab.is_empty() and at.distance_to(crab.at + UP * 0.28) <= r and sees(at, crab.at + UP * 0.28):
		rattle(crab.at + UP * 0.23)
		crab.clear()
		note("steamed", at)
	for e: Dictionary in rack.duplicate():
		if e.at.distance_to(at) < r and sees(at, e.at):
			rattle(e.at)
			rack.erase(e)
			note("gap", e.at)
	if not trap.is_empty() and at.distance_to(trap.at) <= r:
		trap.clear()
		note("thawed", at)


func work(dt: float) -> void:
	tracks = tracks.filter(func(e): return age - float(e.born) < float(cfg.break_s))
	broken = broken.filter(func(e): return age - float(e.born) < float(cfg.break_s))
	if retired:
		return
	for p: SolidPieces.Piece in thrown:
		if p.ward_hit and not told.has("ward"):
			note("ward")
		if p.in_flight() and not _magnet(p) and Iron.steer(self, p, Iron.targets(self), dt, float(cfg.turn_deg_s)) and not told.has("bent"):
			note("bent", p.pos)
	if not _reply.is_empty():
		_fist()
	if not crab.is_empty():
		_scuttle(dt)
	if not rack.is_empty():
		_close_rack()
	if not trap.is_empty():
		_ankle()
	if not _ring.is_empty():
		_spread(dt)
	_stream(dt)
	lock.step(dt)


func hazard(at: Vector3) -> Vector3:
	if not trap.is_empty() and near_flat(trap.at, at, float(trap.r)):
		return trap.at
	if not crab.is_empty() and near_flat(crab.at, at, float(cfg.claw_m)):
		return crab.at
	for e: Dictionary in rack:
		if near_flat(e.base, at, float(cfg.catch_m)):
			return e.base
	return Vector3.INF


func busy() -> bool:
	return not rack.is_empty() or not crab.is_empty() or not tracks.is_empty() or not broken.is_empty() or not lock.active.is_empty() or not lock.pending.is_empty() or not _ring.is_empty() or not _reply.is_empty()


func retire() -> void:
	super()
	lock.close()
	rack.clear()
	crab.clear()
	ray.clear()
	_reply.clear()
	_ring.clear()
	held = -1.0
	coat = 0.0


func _exit_tree() -> void:
	if lock != null:
		lock.close()
	super()


func paint(out: Array) -> void:
	Art.paint(self, out)
